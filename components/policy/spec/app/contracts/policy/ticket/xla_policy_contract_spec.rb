# frozen_string_literal: true

require_relative '../../../../spec_helper'

# Classification: High
# Type: Happy Path / Edge Case
# Scenario: XLA policy contract behavior, normalization, and param handling
# Impact: Ensures contract wiring, meta resolution, and param sanitization work correctly
RSpec.describe Policy::Contracts::Ticket::XlaPolicyContract, type: :model do
  subject(:contract) { described_class.new }

  describe '#module_type' do
    it 'returns :ticket' do
      expect(contract.module_type).to eq(:ticket)
    end
  end

  describe '#policy_type' do
    it 'returns :xla_policy' do
      expect(contract.policy_type).to eq(:xla_policy)
    end
  end

  describe '#max_policies' do
    context 'when global workspace' do
      before { allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: true)) }

      it 'returns 50' do
        expect(contract.max_policies).to eq(50)
      end
    end

    context 'when local workspace' do
      before { allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: false)) }

      it 'returns 100' do
        expect(contract.max_policies).to eq(100)
      end
    end
  end

  describe '#permitted_params' do
    it 'includes base params plus escalations' do
      params = contract.permitted_params
      expect(params).to include(:name, :description, :module_type, :active, :is_default)
      expect(params).to include({ escalations: {} })
    end
  end

  describe '#associated_models' do
    it 'includes :escalation for N+1 prevention in xla_common view' do
      expect(contract.associated_models).to include(:escalation)
    end
  end

  describe '#policy_model_class' do
    it 'returns Policy::Ticket::XlaPolicy' do
      expect(contract.policy_model_class).to eq(::Policy::Ticket::XlaPolicy)
    end
  end

  describe '#blueprint' do
    it 'returns XlaPolicyBlueprint' do
      expect(contract.blueprint).to eq(::Policy::Ticket::XlaPolicyBlueprint)
    end
  end

  describe '#response_view' do
    it 'returns :xla_common' do
      expect(contract.response_view).to eq(:xla_common)
    end
  end

  describe '#required_feature_flag' do
    it 'returns :itsm_ticket_xla_policy' do
      expect(contract.required_feature_flag).to eq(:itsm_ticket_xla_policy)
    end
  end

  describe '#validator_for' do
    it 'returns an XlaPolicy::Validation instance' do
      params = { name: 'Test', module_type: 'ticket', condition_data: {}, action_data: {}, escalations: {} }
      validator = contract.validator_for(params)
      expect(validator).to be_a(::Policy::Policies::Ticket::XlaPolicy::Validation)
    end

    # Edge Case: control params are excluded
    it 'excludes control params' do
      params = { name: 'Test', module_type: 'ticket', policy_type: :xla_policy, save_as_draft: 'true' }
      expect(::Policy::Policies::Ticket::XlaPolicy::Validation).to receive(:new)
        .with(hash_excluding(:policy_type, :save_as_draft))
        .and_call_original
      contract.validator_for(params)
    end
  end

  describe '#delegator_for' do
    it 'returns an XlaPolicyDelegator' do
      workspace = double('Workspace')
      scope = double('Scope')
      allow(scope).to receive(:not_deleted).and_return(scope)
      allow(workspace).to receive(:ticket_xla_policies).and_return(scope)
      policy = double('Policy')

      delegator = contract.delegator_for(policy, action: :create, workspace: workspace)
      expect(delegator).to be_a(::Policy::Ticket::XlaPolicyDelegator)
    end
  end

  describe '#assign_type_specific_attributes' do
    let(:account) { double('Account', id: 1) }

    before { allow(Account).to receive(:current).and_return(account) }

    context 'when escalations param is present' do
      # Happy Scenario: escalation config is set
      it 'assigns escalation_config to the escalation record' do
        escalation = double('Escalation')
        allow(escalation).to receive(:escalation_config=)
        policy = double('Policy', escalation: escalation)

        contract.send(:assign_type_specific_attributes, policy, { escalations: { 'level_1' => { time: 60 } } })

        expect(escalation).to have_received(:escalation_config=).with({ 'level_1' => { time: 60 } })
      end

      # Edge Case: policy has no escalation, builds one
      it 'builds an escalation when policy has none' do
        escalation = double('Escalation')
        allow(escalation).to receive(:escalation_config=)
        policy = double('Policy', escalation: nil)
        allow(policy).to receive(:build_escalation).and_return(escalation)

        contract.send(:assign_type_specific_attributes, policy, { escalations: { 'level_1' => {} } })

        expect(policy).to have_received(:build_escalation).with(account_id: 1)
        expect(escalation).to have_received(:escalation_config=)
      end
    end

    context 'when escalations param is absent' do
      # Edge Case: no escalations in params, nothing happens
      it 'does not touch escalation' do
        policy = double('Policy')
        expect(policy).not_to receive(:escalation)

        contract.send(:assign_type_specific_attributes, policy, { name: 'Test' })
      end
    end
  end

  describe '#assign_policy_detail' do
    it 'normalizes action_data into canonical sorted format (deductions ASC then rewards DESC)' do
      detail = double('PolicyDetail')
      allow(detail).to receive(:condition_data=)
      allow(detail).to receive(:action_data=)
      policy = double('Policy', policy_detail: detail)

      params = {
        condition_data: { all: [] },
        action_data: {
          theme_weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            all: [{
              reliability: {
                due_by: {
                  rewards: { any: [{ score: 5, operator: 'x' }, { score: 10, operator: 'y' }] },
                  deductions: { any: [{ score: -30, operator: 'a' }, { score: -50, operator: 'b' }] }
                }
              }
            }]
          }
        }
      }

      contract.send(:assign_policy_detail, policy, params)

      expect(detail).to have_received(:action_data=) do |assigned|
        rule = assigned.dig(:conditions, :reliability, :due_by)
        scores = rule[:any].map { |c| c[:score] }
        expect(scores).to eq([-50, -30, 10, 5])
      end
    end

    it 'skips normalization when action_data is absent' do
      detail = double('PolicyDetail')
      allow(detail).to receive(:condition_data=)
      expect(detail).not_to receive(:action_data=)
      policy = double('Policy', policy_detail: detail)

      contract.send(:assign_policy_detail, policy, { condition_data: { all: [] } })
      expect(detail).to have_received(:condition_data=).with({ all: [] })
    end
  end
end
