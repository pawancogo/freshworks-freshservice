# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe PolicyConcerns::Xla, type: :unit do
  # Minimal host: stub out the AR hooks the concern's `included do` block
  # needs (has_one, delegate, before_validation) so we can focus on the
  # behavioral methods this concern adds.
  let(:host_class) do
    klass = Class.new do
      attr_accessor :id, :account_id, :workspace, :xla_detail
      attr_writer :new_record

      def self.name = 'DummyXlaHost'

      def initialize(id: 1, account_id: 42, workspace: nil, xla_detail: nil, new_record: false)
        @id, @account_id, @workspace, @xla_detail = id, account_id, workspace, xla_detail
        @new_record = new_record
      end

      # Default to persisted record; individual tests flip this via the writer.
      def new_record?
        @new_record == true
      end

      def build_xla_detail(attrs = {})
        @xla_detail = OpenStruct.new(attrs.merge(xla_policy_id: nil))
      end
    end

    # Stub ActiveRecord macro APIs without `def self.has_one` (Naming/PredicateName).
    noop_macro = proc { |*| }
    %i[has_one accepts_nested_attributes_for delegate before_validation after_commit set_callback].each do |hook|
      klass.singleton_class.define_method(hook, noop_macro)
    end

    klass.include(PolicyConcerns::Xla)
    klass
  end

  let(:xla_policy_config) do
    Module.new do
      module_function

      def policy_type = :xla_policy
      def module_type = :ticket
      def should_compute_score?(_entity) = true
      def entity_metrics_builder    = :metrics_builder_class # stubbed per-test
    end
  end

  let(:metrics_builder_class) { double('MetricsBuilderClass') }
  let(:metrics_builder)       { double('MetricsBuilder') }
  # The concern calls `.new(entity_metrics_hash:, action_data:).call` on the
  # service -- use a plain double so we don't need to verify the real class's
  # kwargs signature.
  let(:score_service_instance) { double('XlaScoreComputationServiceInstance') }
  let(:score_service_class)    { double('XlaScoreComputationServiceClass', new: score_service_instance) }
  let(:policy_fetcher_class)   { double('PolicyFetcherServiceClass') }
  let(:policy_fetcher)         { double('PolicyFetcherServiceInstance') }

  before do
    stub_const('::XlaScore::XlaScoreComputationService', score_service_class)
    stub_const('::Policy::Public::PolicyFetcherService', policy_fetcher_class)
    allow(xla_policy_config).to receive(:entity_metrics_builder).and_return(metrics_builder_class)
    allow(metrics_builder_class).to receive(:new).and_return(metrics_builder)
    allow(policy_fetcher_class).to receive(:new).and_return(policy_fetcher)
    # Account.current fallback for ensure_xla_detail and Sidekiq client middleware
    # (SidekiqBlacklist#slow_queue_for_tenant? calls Account.current.bg_blacklists).
    account_current = OpenStruct.new(id: 42)
    account_current.define_singleton_method(:bg_blacklists) { |_key| nil }
    account_stub = Class.new { define_singleton_method(:current) { account_current } }
    stub_const('::Account', account_stub)
  end

  let(:instance) { host_class.new }

  # A host with xla_policy_config available (imitates what register_policy_callbacks would define).
  # Capture the spec's `let(:xla_policy_config)` into a local so the
  # `define_method` block closes over it lexically. Without the local,
  # `xla_policy_config` inside the block would be interpreted as
  # `self.xla_policy_config` at call time -- i.e. the just-defined method --
  # causing unbounded recursion (SystemStackError).
  before do
    spec_xla_policy_config = xla_policy_config
    host_class.send(:define_method, :xla_policy_config) { spec_xla_policy_config }
    host_class.send(:private, :xla_policy_config)
    instance # force lazy init
  end

  describe 'XLA_SCORE_UPDATE_ALLOWED_KEYS' do
    it 'whitelists scores and levels' do
      expect(described_class::XLA_SCORE_UPDATE_ALLOWED_KEYS).to contain_exactly(
        :xla_score, :reliability_score, :quality_score, :effort_score,
        :xla_score_level, :reliability_score_level, :quality_score_level, :effort_score_level,
        :meta
      )
    end
  end

  describe '#cached_xla_policy_details' do
    it 'returns {} when xla_detail is nil' do
      expect(instance.cached_xla_policy_details).to eq({})
    end

    it 'returns {} when xla_policy_id is blank' do
      instance.xla_detail = OpenStruct.new(xla_policy_id: nil)
      expect(instance.cached_xla_policy_details).to eq({})
    end

    it 'delegates to PolicyFetcherService and memoizes by policy_id' do
      instance.xla_detail = OpenStruct.new(xla_policy_id: 7)
      allow(policy_fetcher).to receive(:call).and_return({ action_data: { x: 1 } })

      first  = instance.cached_xla_policy_details
      second = instance.cached_xla_policy_details

      expect(first).to eq({ action_data: { x: 1 } })
      expect(second).to equal(first)
      expect(policy_fetcher_class).to have_received(:new).once.with(
        policy_id: 7, module_type: :ticket, policy_type: :xla_policy
      )
    end

    it 'caches per policy_id so a policy change re-fetches' do
      instance.xla_detail = OpenStruct.new(xla_policy_id: 1)
      allow(policy_fetcher).to receive(:call).and_return({ action_data: { a: 1 } })
      instance.cached_xla_policy_details

      instance.xla_detail.xla_policy_id = 2
      allow(policy_fetcher).to receive(:call).and_return({ action_data: { b: 2 } })
      result = instance.cached_xla_policy_details

      expect(result).to eq({ action_data: { b: 2 } })
      expect(policy_fetcher_class).to have_received(:new).twice
    end
  end

  describe '#reset_xla_policy_cache (private)' do
    it 'clears the memoized cache' do
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => {} })
      instance.send(:reset_xla_policy_cache)
      expect(instance.instance_variable_get(:@cached_xla_policy_details)).to be_nil
    end
  end

  describe '#on_xla_policy_matched (private)' do
    context 'when matched policy is present' do
      it 'builds xla_detail when missing and assigns the matched policy id (new record)' do
        instance.new_record = true
        matched = double('Policy', id: 99)
        instance.send(:on_xla_policy_matched, matched)
        expect(instance.xla_detail.xla_policy_id).to eq(99)
      end

      it 'reuses existing xla_detail instead of rebuilding' do
        existing = OpenStruct.new(xla_policy_id: 5)
        instance.xla_detail = existing
        instance.send(:on_xla_policy_matched, double(id: 6))
        expect(instance.xla_detail).to equal(existing)
        expect(instance.xla_detail.xla_policy_id).to eq(6)
      end
    end

    context 'when matched policy is blank (invalid_matched_policy? guard fires)' do
      it 'does NOT build an xla_detail on create when no policy matched (new_record + blank policy)' do
        instance.new_record = true
        instance.xla_detail = nil
        instance.send(:on_xla_policy_matched, nil)
        expect(instance.xla_detail).to be_nil
      end

      it 'does NOT touch xla_detail on update when no policy matched and no existing xla_detail' do
        instance.new_record = false
        instance.xla_detail = nil
        instance.send(:on_xla_policy_matched, nil)
        expect(instance.xla_detail).to be_nil
      end

      it 'DOES nil the xla_policy_id on update when no policy matched but an existing xla_detail exists' do
        # Guard short-circuits ONLY when xla_detail is also blank. With an
        # existing xla_detail we fall through and reset the bound policy id.
        instance.new_record = false
        existing = OpenStruct.new(xla_policy_id: 88)
        instance.xla_detail = existing
        instance.send(:on_xla_policy_matched, nil)
        expect(instance.xla_detail).to equal(existing)
        expect(instance.xla_detail.xla_policy_id).to be_nil
      end
    end
  end

  describe '#invalid_matched_policy? (private, guard for on_xla_policy_matched)' do
    it 'returns true for a new record with no matched policy' do
      instance.new_record = true
      instance.xla_detail = nil
      expect(instance.send(:invalid_matched_policy?, nil)).to be(true)
    end

    it 'returns true for a persisted record with no matched policy AND no xla_detail' do
      instance.new_record = false
      instance.xla_detail = nil
      expect(instance.send(:invalid_matched_policy?, nil)).to be(true)
    end

    it 'returns nil (falsy) for a persisted record with no matched policy BUT an existing xla_detail' do
      instance.new_record = false
      instance.xla_detail = OpenStruct.new(xla_policy_id: 1)
      expect(instance.send(:invalid_matched_policy?, nil)).to be_nil
    end

    it 'returns nil (falsy) when a matched policy is present (both new and persisted records)' do
      matched = double('Policy', id: 10, blank?: false)
      instance.new_record = true
      expect(instance.send(:invalid_matched_policy?, matched)).to be_nil
      instance.new_record = false
      expect(instance.send(:invalid_matched_policy?, matched)).to be_nil
    end

    it 'returns true for a new record with no matched policy regardless of whether xla_detail already exists' do
      instance.new_record = true
      instance.xla_detail = OpenStruct.new(xla_policy_id: 7)
      expect(instance.send(:invalid_matched_policy?, nil)).to be(true)
    end
  end

  describe '#compute_xla_score (public business method -- pure, no DB writes)' do
    let(:action_data)    { { theme_weightages: {} } }
    let(:policy_details) { { action_data: action_data, active: true } }
    let(:score_payload)  { { xla_score: 80, reliability_score: 90, xla_score_level: 'good', not_allowed: 'x' } }

    before do
      instance.xla_detail = OpenStruct.new(xla_policy_id: 1)
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => policy_details })
      allow(metrics_builder).to receive(:call).and_return({ metric: 1 })
      allow(score_service_instance).to receive(:call).and_return(score_payload)
      # Even though compute is pure, wire the method so a test asserting
      # "never writes" can fail loudly if that invariant regresses.
      allow(instance.xla_detail).to receive(:update_columns)
    end

    it 'returns nil and skips compute when should_compute_score? is false' do
      allow(xla_policy_config).to receive(:should_compute_score?).and_return(false)
      expect(score_service_class).not_to receive(:new)
      expect(instance.compute_xla_score).to be_nil
    end

    it 'returns nil when policy_details are blank' do
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => {} })
      expect(score_service_class).not_to receive(:new)
      expect(instance.compute_xla_score).to be_nil
    end

    it 'returns nil when action_data is blank' do
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => { action_data: {}, active: true } })
      expect(instance.compute_xla_score).to be_nil
    end

    it 'returns nil when the bound policy is inactive (no recompute over stale snapshot)' do
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => { action_data: action_data, active: false } })
      expect(instance.compute_xla_score).to be_nil
    end

    it 'returns the raw service result and NEVER writes to xla_detail' do
      result = instance.compute_xla_score
      expect(result).to eq(score_payload)
      expect(score_service_class).to have_received(:new).with(
        entity_metrics_hash: { metric: 1 },
        action_data: action_data,
        protips_display_overrides: {}
      )
      expect(score_service_instance).to have_received(:call)
      expect(instance.xla_detail).not_to have_received(:update_columns)
    end

    it 'passes protips_display_overrides from the metrics builder when supported' do
      overrides = { resolution_time_bhrs: { unit: 'seconds', value: '2026-01-01T00:00:00Z' } }
      builder = Class.new do
        define_method(:call) { { metric: 1 } }
        define_method(:protips_display_overrides) { overrides }
      end.new
      allow(metrics_builder_class).to receive(:new).with(instance).and_return(builder)

      instance.compute_xla_score
      expect(score_service_class).to have_received(:new).with(
        hash_including(protips_display_overrides: overrides)
      )
    end

    it 'passes empty protips_display_overrides when the builder does not implement the hook' do
      builder = Class.new do
        define_method(:call) { { metric: 1 } }
      end.new
      allow(metrics_builder_class).to receive(:new).with(instance).and_return(builder)

      instance.compute_xla_score
      expect(score_service_class).to have_received(:new).with(
        hash_including(protips_display_overrides: {})
      )
    end

    it 'rescues and logs any error raised by the service, returning nil' do
      allow(score_service_instance).to receive(:call).and_raise(StandardError, 'boom')
      expect(Rails.logger).to receive(:error).with(/\[XLA\] compute_xla_score failed.*boom/).at_least(:once)
      expect(instance.compute_xla_score).to be_nil
    end
  end

  describe '#update_xla_score (private -- after_commit wrapper)' do
    let(:action_data)    { { theme_weightages: {} } }
    let(:policy_details) { { action_data: action_data, active: true } }
    let(:score_payload)  { { xla_score: 80, reliability_score: 90, xla_score_level: 'good', not_allowed: 'x' } }

    before do
      instance.xla_detail = OpenStruct.new(xla_policy_id: 1)
      instance.instance_variable_set(:@cached_xla_policy_details, { 1 => policy_details })
      allow(metrics_builder).to receive(:call).and_return({ metric: 1 })
      allow(score_service_instance).to receive(:call).and_return(score_payload)
      allow(instance.xla_detail).to receive(:update_columns)
      allow(::Escalation::Trigger).to receive(:send_to_sidekiq!)
    end

    it 'persists only whitelisted keys when compute returns a score' do
      instance.send(:update_xla_score)
      expect(instance.xla_detail).to have_received(:update_columns).with(
        hash_including(xla_score: 80, reliability_score: 90, xla_score_level: 'good')
      )
      expect(instance.xla_detail).to have_received(:update_columns) do |payload|
        expect(payload).not_to have_key(:not_allowed)
      end
    end

    it 'is a no-op when compute returns nil' do
      allow(instance).to receive(:compute_xla_score).and_return(nil)
      instance.send(:update_xla_score)
      expect(instance.xla_detail).not_to have_received(:update_columns)
    end
  end

  describe '.handle_xla_operations' do
    it 'registers policy callbacks and wires update_xla_score to after_commit' do
      expect(host_class).to receive(:register_policy_callbacks).with(xla_policy_config)
      expect(host_class).to receive(:after_commit).with(
        :update_xla_score,
        hash_including(on: %i[create update])
      )
      host_class.handle_xla_operations(policy_config: xla_policy_config)
    end

    it 'forwards if/unless to register_policy_callbacks and after_commit' do
      guard = -> { true }
      expect(host_class).to receive(:register_policy_callbacks).with(xla_policy_config, if: guard)
      expect(host_class).to receive(:after_commit).with(
        :update_xla_score,
        hash_including(on: %i[create update], if: guard)
      )
      host_class.handle_xla_operations(policy_config: xla_policy_config, if: guard)
    end
  end
end
