# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::Policies::PolicyMatcherService, type: :unit do
  subject(:service) do
    described_class.new(
      entity_hash: entity_hash,
      workspace: workspace,
      module_type: module_type,
      policy_type: policy_type
    )
  end

  let(:module_type) { :ticket }
  let(:policy_type) { :xla_policy }
  let(:entity_hash) { { priority: 2, status: 'open' }.with_indifferent_access }
  let(:workspace)   { double('Workspace') }

  let(:global_workspace) { double('GlobalWorkspace') }

  # `active.order(:position)` returns a plain Array in tests so #find iterates
  # as Enumerable. Each element looks like a policy record.
  def policy_double(id:, condition_data:, matches: false)
    double("Policy##{id}", id: id, condition_data: condition_data).tap do |p|
      allow(p).to receive(:condition_data).and_return(condition_data)
      stub_matcher_for(p, matches)
    end
  end

  # Helper: stub HashBasedNestedConditionEvaluator so we can control matching
  # without reimplementing the evaluator's semantics in this spec.
  def stub_matcher_for(policy, match_value)
    allow(nested_evaluator_class).to receive(:new) do |ehash, mtype|
      @last_evaluator_call = { entity_hash: ehash, match_type: mtype }
      evaluator = double('Evaluator')
      allow(evaluator).to receive(:process_block).and_return(match_value)
      evaluator
    end if policy.respond_to?(:condition_data) # eager init
    allow(policy).to receive(:_match_result).and_return(match_value)
  end

  let(:nested_evaluator_class) { class_double('Va::HashBasedNestedConditionEvaluator') }

  before do
    stub_const('Va::HashBasedNestedConditionEvaluator', nested_evaluator_class)

    # Default evaluator: returns false for any policy unless a spec overrides.
    default_evaluator = double('Evaluator')
    allow(default_evaluator).to receive(:process_block).and_return(false)
    allow(nested_evaluator_class).to receive(:new).and_return(default_evaluator)

    # Account.current fallback for global_workspace_from_cache.
    account = double('Account')
    allow(account).to receive(:global_workspace_from_cache).and_return(global_workspace)
    allow(::Account).to receive(:current).and_return(account)

    # Both workspaces need to respond to `ticket_xla_policies` and chain
    # `active.order(position: :asc)`. Build a simple helper for that.
    stub_workspace(workspace, policies: [])
    stub_workspace(global_workspace, policies: [])
  end

  def stub_workspace(workspace_obj, policies:)
    scoper = double('ScoperRelation')
    allow(workspace_obj).to receive(:ticket_xla_policies).and_return(scoper)
    allow(scoper).to receive(:active).and_return(scoper)
    allow(scoper).to receive(:order).with(position: :asc).and_return(policies)
    policies
  end

  def build_condition(match_type: :any, rules: [{ field: 'priority', operator: 'is', value: '2' }])
    { match_type => rules }
  end

  describe '#initialize' do
    it 'normalizes entity_hash with indifferent access' do
      s = described_class.new(
        entity_hash: { 'priority' => 2 },
        workspace: workspace,
        module_type: module_type,
        policy_type: policy_type
      )
      expect(s.entity_hash[:priority]).to eq(2)
      expect(s.entity_hash['priority']).to eq(2)
    end

    it 'coerces module_type and policy_type to symbols' do
      s = described_class.new(
        entity_hash: {},
        workspace: workspace,
        module_type: 'ticket',
        policy_type: 'xla_policy'
      )
      expect(s.module_type).to eq(:ticket)
      expect(s.policy_type).to eq(:xla_policy)
    end
  end

  describe '#find_matching_policy' do
    context 'SCOPER_REGISTRY gating' do
      it 'uses :ticket_xla_policies for [ticket, xla_policy]' do
        service.find_matching_policy
        expect(workspace).to have_received(:ticket_xla_policies)
      end

      it 'raises ArgumentError for an unsupported (module_type, policy_type) pair' do
        s = described_class.new(
          entity_hash: {},
          workspace: workspace,
          module_type: :unknown_entity,
          policy_type: :unknown_policy
        )
        expect { s.find_matching_policy }.to raise_error(
          ArgumentError, /Unsupported module_type: unknown_entity, policy_type: unknown_policy/
        )
      end
    end

    context 'when a workspace-scoped policy matches' do
      let(:matching_policy) { double('MatchingPolicy', condition_data: build_condition) }

      before do
        stub_workspace(workspace, policies: [matching_policy])
        evaluator = double('Evaluator', process_block: true)
        allow(nested_evaluator_class).to receive(:new).and_return(evaluator)
      end

      it 'returns the first match from the workspace scope' do
        expect(service.find_matching_policy).to eq(matching_policy)
      end

      it 'does not fall back to the global workspace' do
        service.find_matching_policy
        expect(global_workspace).not_to have_received(:ticket_xla_policies)
      end
    end

    context 'when no workspace policy matches (falls back to global workspace)' do
      let(:global_policy) { double('GlobalPolicy', condition_data: build_condition) }

      before do
        stub_workspace(workspace, policies: [double('NonMatchingPolicy', condition_data: build_condition)])
        stub_workspace(global_workspace, policies: [global_policy])

        # First call: returns false; second call: returns true.
        call = 0
        allow(nested_evaluator_class).to receive(:new) do
          evaluator = double('Evaluator')
          call += 1
          allow(evaluator).to receive(:process_block).and_return(call >= 2)
          evaluator
        end
      end

      it 'returns the first matching policy from the global workspace' do
        expect(service.find_matching_policy).to eq(global_policy)
      end
    end

    context 'when no policy matches anywhere' do
      before do
        stub_workspace(workspace, policies: [double('P', condition_data: build_condition)])
        stub_workspace(global_workspace, policies: [double('GP', condition_data: build_condition)])
      end

      it 'returns nil' do
        expect(service.find_matching_policy).to be_nil
      end
    end

    context 'policies with blank condition_data' do
      it 'skips policies that carry no conditions (never matches)' do
        blank_policy = double('BlankConditionPolicy', condition_data: nil)
        stub_workspace(workspace, policies: [blank_policy])
        stub_workspace(global_workspace, policies: [])
        expect(service.find_matching_policy).to be_nil
      end
    end

    context 'date field operators' do
      let(:date_rule) do
        {
          operator: 'is_in_the_range',
          field: 'created_at',
          value: %w[2026-01-01 2026-01-31]
        }
      end
      let(:policy_with_date_condition) do
        double('Policy', condition_data: { 'any' => [date_rule.dup] })
      end

      before do
        stub_workspace(workspace, policies: [policy_with_date_condition])
      end

      it 'coerces the is_in_the_range values to Date before forwarding to the evaluator' do
        captured = {}
        evaluator = double('Evaluator')
        allow(evaluator).to receive(:process_block) do |parsed|
          captured[:parsed] = parsed
          true
        end
        allow(nested_evaluator_class).to receive(:new).and_return(evaluator)

        service.find_matching_policy
        forwarded_rule = captured[:parsed].first
        expect(forwarded_rule[:value]).to all(be_a(Date))
        expect(forwarded_rule[:value].map(&:iso8601)).to eq(%w[2026-01-01 2026-01-31])
      end

      it 'does NOT coerce values for non-date operators' do
        captured = {}
        evaluator = double('Evaluator')
        allow(evaluator).to receive(:process_block) do |parsed|
          captured[:parsed] = parsed
          true
        end
        allow(nested_evaluator_class).to receive(:new).and_return(evaluator)

        non_date_policy = double('Policy',
          condition_data: { 'any' => [{ operator: 'is', field: 'priority', value: '2' }] })
        stub_workspace(workspace, policies: [non_date_policy])

        service.find_matching_policy
        expect(captured[:parsed].first[:value]).to eq('2')
      end
    end

    context 'match_type propagation into the evaluator' do
      it 'forwards the first condition key (:any / :all) into the nested evaluator' do
        policy = double('Policy', condition_data: { 'all' => [{ field: 'priority', operator: 'is', value: '1' }] })
        stub_workspace(workspace, policies: [policy])
        captured = {}
        allow(nested_evaluator_class).to receive(:new) do |ehash, mtype|
          captured[:match_type] = mtype
          captured[:entity_hash] = ehash
          double('Evaluator', process_block: true)
        end

        service.find_matching_policy
        expect(captured[:match_type]).to eq(:all)
        expect(captured[:entity_hash]).to eq(service.entity_hash)
      end
    end
  end

  describe '#global_workspace (memoization)' do
    it 'resolves Account.current.global_workspace_from_cache exactly once across calls' do
      stub_workspace(workspace, policies: [])
      stub_workspace(global_workspace, policies: [])
      service.find_matching_policy
      service.find_matching_policy
      expect(::Account.current).to have_received(:global_workspace_from_cache).once
    end
  end
end
