# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Contracts::Change::RiskPolicyContract, type: :model do
  include Policy::RiskPolicyHelper

  subject(:contract) { described_class.new }

  describe '#required_feature_flag' do
    it 'returns itsm_change_risk_mgmt' do
      expect(contract.required_feature_flag).to eq(:itsm_change_risk_mgmt)
    end
  end

  describe '#permitted_params' do
    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Verify draft-related params are permitted
    # Impact: Ensures save_as_draft and published_policy_id flow through
    it 'includes save_as_draft and published_policy_id' do
      params = contract.permitted_params
      expect(params).to include(:save_as_draft)
      expect(params).to include(:published_policy_id)
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Verify risk-policy-specific params
    # Impact: Ensures risk_profile_id and survey_id are permitted
    it 'includes risk-policy-specific params' do
      params = contract.permitted_params
      expect(params).to include(:risk_profile_id)
      expect(params).to include(:survey_id)
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Inherits base permitted params
    # Impact: Ensures standard fields like name, description are permitted
    it 'includes base params' do
      params = contract.permitted_params
      expect(params).to include(:name)
      expect(params).to include(:description)
      expect(params).to include(:active)
    end
  end

  describe '#delegator_for' do
    let(:policy_record) do
      double('RiskPolicyRecord',
        name: 'Test',
        module_type: :change,
        policy_type: :risk_policy,
        id: 1,
        published_policy_id: nil
      )
    end

    let(:workspace) do
      ws = double('Workspace', display_id: 1)
      allow(ws).to receive(:change_risk_policies).and_return(double_scoper)
      ws
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Returns RiskPolicyDelegator instead of base PolicyDelegator
    # Impact: Ensures risk-policy-specific validations are applied
    it 'returns a RiskPolicyDelegator' do
      delegator = contract.delegator_for(policy_record, action: :create, workspace: workspace)
      expect(delegator).to be_a(Policy::Change::RiskPolicyDelegator)
    end

    # Classification: Medium Importance
    # Type: Happy Path
    # Scenario: Passes action through to delegator
    # Impact: Ensures correct conditional validations fire
    it 'passes the action to the delegator' do
      delegator = contract.delegator_for(policy_record, action: :draft_create, workspace: workspace)
      expect(delegator.action).to eq(:draft_create)
    end
  end

  describe '#apply_filters' do
    let(:base_scope) { double('Scope') }

    before do
      allow(base_scope).to receive(:where).and_return(base_scope)
    end

    it 'filters by risk_profile_id when present' do
      joined = double('Joined')
      allow(base_scope).to receive(:joins).with(:policy_detail).and_return(joined)
      allow(joined).to receive(:where).and_return(joined)

      contract.apply_filters(base_scope, { risk_profile_id: '5' })
      expect(base_scope).to have_received(:joins).with(:policy_detail)
    end

    it 'filters by profile_id as fallback' do
      joined = double('Joined')
      allow(base_scope).to receive(:joins).with(:policy_detail).and_return(joined)
      allow(joined).to receive(:where).and_return(joined)

      contract.apply_filters(base_scope, { profile_id: '3' })
      expect(base_scope).to have_received(:joins).with(:policy_detail)
    end

    it 'filters by survey_id when present' do
      joined = double('Joined')
      allow(base_scope).to receive(:joins).with(:policy_detail).and_return(joined)
      allow(joined).to receive(:select).and_return([])

      contract.apply_filters(base_scope, { survey_id: '7' })
      expect(base_scope).to have_received(:joins).with(:policy_detail)
      expect(joined).to have_received(:select)
    end

    it 'skips risk_profile and survey filters when params are absent' do
      expect(base_scope).not_to receive(:joins)
      contract.apply_filters(base_scope, {})
    end
  end

  describe '#pre_actions' do
    it 'returns a SurveyRiskPolicyPreAction for create, update, destroy' do
      %i[create update destroy].each do |action_name|
        actions = contract.pre_actions(action_name)
        expect(actions.size).to eq(1)
        expect(actions.first).to be_a(ContractActions::Change::SurveyRiskPolicyPreAction)
      end
    end

    it 'returns empty array for other actions' do
      expect(contract.pre_actions(:index)).to eq([])
      expect(contract.pre_actions(:show)).to eq([])
    end
  end

  describe '#post_actions' do
    it 'returns a SurveyRiskPolicyPostAction for create, update, destroy' do
      %i[create update destroy].each do |action_name|
        actions = contract.post_actions(action_name)
        expect(actions.size).to eq(1)
        expect(actions.first).to be_a(ContractActions::Change::SurveyRiskPolicyPostAction)
      end
    end

    it 'returns empty array for other actions' do
      expect(contract.post_actions(:index)).to eq([])
      expect(contract.post_actions(:show)).to eq([])
    end
  end

  describe '#apply_filters — survey_id block body' do
    it 'selects policies matching the given survey_id' do
      matching = double('Policy', survey_id: '7')
      non_matching = double('Policy', survey_id: '99')
      joined = double('Joined')
      allow(joined).to receive(:select).and_yield(matching).and_yield(non_matching).and_return([matching])
      allow(joined).to receive(:joins).with(:policy_detail).and_return(joined)
      scope = double('Scope')
      allow(scope).to receive(:where).and_return(scope)
      allow(scope).to receive(:joins).with(:policy_detail).and_return(joined)

      result = contract.apply_filters(scope, { survey_id: '7' })
      expect(result).to eq([matching])
    end
  end

  describe '#assign_type_specific_attributes (via assign_attributes)' do
    let(:policy_detail) { double('PolicyDetail', action_data: {}, 'action_data=': nil) }
    let(:policy_record) do
      record = double('RiskPolicyRecord')
      allow(record).to receive(:assign_attributes)
      allow(record).to receive(:policy_detail).and_return(policy_detail)
      allow(record).to receive(:published_policy_id=)
      record
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Assigns published_policy_id when present in params
    # Impact: Links draft to its published counterpart
    it 'assigns published_policy_id from params' do
      params = { name: 'Test', published_policy_id: 42 }
      expect(policy_record).to receive(:published_policy_id=).with(42)
      contract.assign_attributes(policy_record, params)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Does not assign published_policy_id when absent
    # Impact: Avoids overwriting existing value
    it 'does not assign published_policy_id when not in params' do
      params = { name: 'Test' }
      expect(policy_record).not_to receive(:published_policy_id=)
      contract.assign_attributes(policy_record, params)
    end
  end
end
