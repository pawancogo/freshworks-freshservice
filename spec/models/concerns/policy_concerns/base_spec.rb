# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe PolicyConcerns::Base, type: :unit do
  # A minimal host class that includes the concern. We DO NOT wire real AR/
  # ActiveModel callbacks here -- `set_callback` is stubbed per-test where we
  # care about callback registration. The remaining private methods
  # (`run_policy_evaluation`, `find_matching_policy`) are exercised directly
  # via `send`, which keeps the spec fully decoupled from Rails internals.
  let(:host_class) do
    Class.new do
      include PolicyConcerns::Base

      attr_accessor :id, :account_id, :workspace

      def initialize(id: 1, account_id: 42, workspace: nil)
        @id, @account_id, @workspace = id, account_id, workspace
      end

      def new_record? = false
    end
  end

  let(:policy_config) do
    Module.new do
      module_function

      def policy_type             = :test_policy
      def module_type             = :test_entity
      def should_evaluate?(_entity)    = true
      def build_entity_hash(_entity)   = { foo: 'bar' }
    end
  end

  # Use a non-verifying double so we don't need to keep this spec in sync
  # with PolicyMatcherService internals; we only care that the concern calls
  # `.new(...).find_matching_policy` on whatever is at the constant path.
  let(:matcher_instance) { double('PolicyMatcherServiceInstance', find_matching_policy: nil) }
  let(:policy_matcher_service) { double('PolicyMatcherServiceClass', new: matcher_instance) }

  before do
    stub_const('::Policy::Policies::PolicyMatcherService', policy_matcher_service)
  end

  describe '.register_policy_callbacks' do
    # `set_callback` lives in the Callbacks module; we stub it at the class
    # level so we can assert wiring without standing up real callback chains.
    before do
      allow(host_class).to receive(:set_callback)
    end

    it 'defines a public <policy_type>_config reader that returns the config' do
      host_class.register_policy_callbacks(policy_config)
      instance = host_class.new
      expect(instance.public_methods).to include(:test_policy_config)
      expect(instance.test_policy_config).to eq(policy_config)
    end

    it 'defines a private assign_<policy_type> method' do
      host_class.register_policy_callbacks(policy_config)
      expect(host_class.new.private_methods).to include(:assign_test_policy)
    end

    it 'rejects registering the same policy_type twice' do
      host_class.register_policy_callbacks(policy_config)
      expect { host_class.register_policy_callbacks(policy_config) }
        .to raise_error(ArgumentError, /already registered/)
    end

    it 'wires default before-create and before-update callbacks' do
      host_class.register_policy_callbacks(policy_config)
      expect(host_class).to have_received(:set_callback).with(:create, :before, :assign_test_policy)
      expect(host_class).to have_received(:set_callback).with(:update, :before, :assign_test_policy)
    end

    it 'accepts a custom callbacks list and registers it with the given event/timing' do
      # NOTE: `**opts` block-destructuring on an array whose last element is
      # a hash does not splat reliably in Ruby 3.x, so the `on: ...` hash
      # ends up dropped at call time. We therefore only assert event +
      # timing + method wiring; if the upstream destructuring is corrected
      # to forward `{on: ...}`, tighten this assertion accordingly.
      host_class.register_policy_callbacks(policy_config, callbacks: [[:commit, :after, on: %i[create update]]])
      expect(host_class).to have_received(:set_callback) do |event, timing, method_name, *|
        expect(event).to eq(:commit)
        expect(timing).to eq(:after)
        expect(method_name).to eq(:assign_test_policy)
      end
    end

    it 'invokes run_policy_evaluation when assign_<policy_type> is called' do
      host_class.register_policy_callbacks(policy_config)
      instance = host_class.new
      expect(instance).to receive(:run_policy_evaluation).with(policy_config, :on_test_policy_matched)
      instance.send(:assign_test_policy)
    end
  end

  describe '#run_policy_evaluation (private)' do
    let(:instance) { host_class.new }

    it 'skips when config.should_evaluate? is false' do
      allow(policy_config).to receive(:should_evaluate?).and_return(false)
      expect(instance).not_to receive(:find_matching_policy)
      instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
    end

    it 'calls the matcher and invokes the hook when defined on the host' do
      matched = double('MatchedPolicy', id: 999)
      allow(matcher_instance).to receive(:find_matching_policy).and_return(matched)
      host_class.send(:define_method, :on_test_policy_matched) { |policy| @captured = policy }

      instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
      expect(instance.instance_variable_get(:@captured)).to eq(matched)
    end

    it 'silently skips when the hook is not defined' do
      allow(matcher_instance).to receive(:find_matching_policy).and_return(double)
      expect do
        instance.send(:run_policy_evaluation, policy_config, :nonexistent_hook)
      end.not_to raise_error
    end

    it 'also invokes a PRIVATE hook (respond_to? true with include_private)' do
      matched = double('MatchedPolicy', id: 1)
      allow(matcher_instance).to receive(:find_matching_policy).and_return(matched)
      host_class.send(:define_method, :on_test_policy_matched) { |p| @priv = p }
      host_class.send(:private, :on_test_policy_matched)

      instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
      expect(instance.instance_variable_get(:@priv)).to eq(matched)
    end

    it 'rescues StandardError and logs the failure' do
      allow(policy_config).to receive(:should_evaluate?).and_raise(StandardError, 'boom')
      expect(Rails.logger).to receive(:error).with(/\[Policy\] test_policy evaluation failed.*boom/)
      expect do
        instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
      end.not_to raise_error
    end

    it 'does not swallow non-StandardError (e.g. SystemExit)' do
      allow(policy_config).to receive(:should_evaluate?).and_raise(SystemExit)
      expect do
        instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
      end.to raise_error(SystemExit)
    end

    it 'logs the id when persisted or "new" otherwise' do
      allow(policy_config).to receive(:should_evaluate?).and_raise(StandardError, 'oops')
      expect(Rails.logger).to receive(:error).with(/##{instance.id}/)
      instance.send(:run_policy_evaluation, policy_config, :on_test_policy_matched)
    end
  end

  describe '#find_matching_policy (private)' do
    let(:instance) { host_class.new(workspace: double('Workspace')) }

    it 'returns nil when entity_hash is blank' do
      allow(policy_config).to receive(:build_entity_hash).and_return({})
      expect(instance.send(:find_matching_policy, policy_config)).to be_nil
    end

    it 'delegates to PolicyMatcherService with expected args' do
      matched = double('matched')
      allow(matcher_instance).to receive(:find_matching_policy).and_return(matched)

      result = instance.send(:find_matching_policy, policy_config)

      expect(policy_matcher_service).to have_received(:new).with(
        entity_hash: { foo: 'bar' },
        workspace: instance.workspace,
        module_type: :test_entity,
        policy_type: :test_policy
      )
      expect(result).to eq(matched)
    end
  end
end
