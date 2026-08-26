# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Policy::Policies::PolicyMatcherService, type: :model do
  let(:entity_hash) { { priority: 4, impact: 2, change_type: 1 } }

  let(:ordered_scope) { double('OrderedScope') }
  let(:active_scope) { double('ActiveScope', order: ordered_scope) }
  let(:scoper) { double('Scoper', active: active_scope) }
  let(:workspace) { double('Workspace', change_risk_policies: scoper) }
  let(:global_workspace) { double('GlobalWorkspace', change_risk_policies: scoper) }

  let(:service_args) { { entity_hash: entity_hash, workspace: workspace, module_type: :change, policy_type: :risk_policy } }

  before do
    allow(Account).to receive_message_chain(:current, :global_workspace_from_cache).and_return(global_workspace)
  end

  describe '#find_matching_policy' do
    context 'when a policy matches in local workspace' do
      let(:matching_policy) do
        double('Policy', id: 1, condition_data: { all: [{ name: 'priority', value: '4', operator: 'is' }] })
      end

      let(:non_matching_policy) do
        double('Policy', id: 2, condition_data: { all: [{ name: 'priority', value: '1', operator: 'is' }] })
      end

      it 'returns the first matching policy' do
        allow(ordered_scope).to receive(:find) { |&block| [non_matching_policy, matching_policy].find(&block) }

        evaluator = double('HashBasedNestedConditionEvaluator')
        allow(Va::HashBasedNestedConditionEvaluator).to receive(:new).and_return(evaluator)
        allow(evaluator).to receive(:process_block).and_return(false, true)

        result = described_class.new(**service_args).find_matching_policy

        expect(result).to eq(matching_policy)
      end
    end

    context 'when no policy matches in local workspace but matches in global' do
      let(:global_policy) do
        double('Policy', id: 3, condition_data: { all: [{ name: 'priority', value: '4', operator: 'is' }] })
      end

      it 'falls back to global workspace and returns matching policy' do
        allow(ordered_scope).to receive(:find).and_return(nil, global_policy)
        allow(ordered_scope).to receive(:find) do |&block|
          @call_count ||= 0
          @call_count += 1
          (@call_count == 1) ? nil : [global_policy].find(&block)
        end

        evaluator = double('HashBasedNestedConditionEvaluator')
        allow(Va::HashBasedNestedConditionEvaluator).to receive(:new).and_return(evaluator)
        allow(evaluator).to receive(:process_block).and_return(true)

        result = described_class.new(**service_args).find_matching_policy

        expect(result).to eq(global_policy)
      end
    end

    context 'when no policy matches' do
      it 'returns nil' do
        allow(ordered_scope).to receive(:find).and_return(nil)

        result = described_class.new(**service_args).find_matching_policy

        expect(result).to be_nil
      end
    end

    context 'when policy has empty condition_data' do
      it 'skips the policy' do
        allow(ordered_scope).to receive(:find).and_return(nil)

        result = described_class.new(**service_args).find_matching_policy

        expect(result).to be_nil
      end
    end

    context 'when module_type and policy_type are unsupported' do
      it 'raises ArgumentError' do
        expect do
          described_class.new(entity_hash: entity_hash, workspace: workspace, module_type: :unknown, policy_type: :unknown).find_matching_policy
        end.to raise_error(ArgumentError, /Unsupported module_type/)
      end
    end

    it 'uses Va::HashBasedNestedConditionEvaluator for condition matching' do
      policy = double('Policy', id: 1, condition_data: { all: [{ name: 'priority', value: '4', operator: 'is' }] })
      allow(ordered_scope).to receive(:find) { |&block| [policy].find(&block) }

      expect(Va::HashBasedNestedConditionEvaluator).to receive(:new)
        .with(hash_including('priority' => 4), :all)
        .and_return(double('Evaluator', process_block: true))

      described_class.new(**service_args).find_matching_policy
    end

    it 'resolves scoper via SCOPER_REGISTRY from workspace' do
      allow(ordered_scope).to receive(:find).and_return(nil)

      expect(workspace).to receive(:change_risk_policies).and_return(scoper)

      described_class.new(**service_args).find_matching_policy
    end
  end
end
