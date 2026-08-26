# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ContractActions::Change::SurveyRiskPolicyPostAction, type: :service do
  subject(:action) { described_class.new }

  let(:workspace) { double('Workspace', display_id: 1) }
  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:scoper).and_return(scope_chain)
    allow(c).to receive(:apply_filters).and_return([])
    c
  end
  let(:scope_chain) do
    s = double('Scope')
    allow(s).to receive(:not_deleted).and_return(s)
    allow(s).to receive(:standalone).and_return(s)
    allow(s).to receive(:includes).and_return(s)
    s
  end

  let(:risk_item) do
    item = double('RiskPolicy', workspace_id: 1, draft?: false)
    allow(item).to receive(:is_a?).with(::Policy::Change::RiskPolicy).and_return(true)
    item
  end

  describe '#call - update action' do
    it 'syncs current survey when survey_id changed' do
      allow(risk_item).to receive(:survey_id).and_return('survey-new')
      context = { previous_survey_id: 'survey-old', contract: contract, workspace: workspace }
      service_new = instance_double(Change::SurveyRiskPolicyService)
      service_old = instance_double(Change::SurveyRiskPolicyService)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-new').and_return(service_new)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-old').and_return(service_old)
      expect(service_new).to receive(:update_risk_settings).with([])
      expect(service_old).to receive(:update_risk_settings).with([])
      action.call(item: risk_item, context: context, action: :update)
    end

    it 'syncs only current when previous_survey_id is nil' do
      allow(risk_item).to receive(:survey_id).and_return('survey-new')
      context = { previous_survey_id: nil, contract: contract, workspace: workspace }
      service = instance_double(Change::SurveyRiskPolicyService)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-new').once.and_return(service)
      expect(service).to receive(:update_risk_settings).with([])
      action.call(item: risk_item, context: context, action: :update)
    end

    it 'does not sync when neither survey exists' do
      allow(risk_item).to receive(:survey_id).and_return(nil)
      context = { previous_survey_id: nil, contract: contract, workspace: workspace }
      expect(Change::SurveyRiskPolicyService).not_to receive(:new)
      action.call(item: risk_item, context: context, action: :update)
    end

    it 'does not sync when survey_id unchanged' do
      allow(risk_item).to receive(:survey_id).and_return('survey-same')
      context = { previous_survey_id: 'survey-same', contract: contract, workspace: workspace }
      service = instance_double(Change::SurveyRiskPolicyService)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-same').once.and_return(service)
      expect(service).to receive(:update_risk_settings).with([])
      action.call(item: risk_item, context: context, action: :update)
    end
  end

  describe '#call - create action' do
    it 'syncs current survey for new policy' do
      allow(risk_item).to receive(:survey_id).and_return('survey-new')
      context = { previous_survey_id: nil, contract: contract, workspace: workspace }
      service = instance_double(Change::SurveyRiskPolicyService)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-new').and_return(service)
      expect(service).to receive(:update_risk_settings).with([])
      action.call(item: risk_item, context: context, action: :create)
    end
  end

  describe '#call - destroy action' do
    it 'syncs previous survey to remove deleted policy' do
      allow(risk_item).to receive(:survey_id).and_return('survey-1')
      context = { previous_survey_id: 'survey-1', contract: contract, workspace: workspace }
      service = instance_double(Change::SurveyRiskPolicyService)
      expect(Change::SurveyRiskPolicyService).to receive(:new).with('survey-1').once.and_return(service)
      expect(service).to receive(:update_risk_settings).with([])
      action.call(item: risk_item, context: context, action: :destroy)
    end

    it 'does not sync when no survey was associated' do
      allow(risk_item).to receive(:survey_id).and_return(nil)
      context = { previous_survey_id: nil, contract: contract, workspace: workspace }
      expect(Change::SurveyRiskPolicyService).not_to receive(:new)
      action.call(item: risk_item, context: context, action: :destroy)
    end
  end

  describe '#call - draft policy' do
    it 'skips sync for draft policies' do
      allow(risk_item).to receive(:draft?).and_return(true)
      allow(risk_item).to receive(:survey_id).and_return('survey-new')
      context = { previous_survey_id: nil, contract: contract, workspace: workspace }
      expect(Change::SurveyRiskPolicyService).not_to receive(:new)
      action.call(item: risk_item, context: context, action: :create)
    end
  end

  describe '#call - non-RiskPolicy item' do
    it 'skips entirely for non-RiskPolicy items' do
      item = double('GenericPolicy')
      allow(item).to receive(:is_a?).with(::Policy::Change::RiskPolicy).and_return(false)
      context = { previous_survey_id: 'survey-1', contract: contract, workspace: workspace }
      expect(Change::SurveyRiskPolicyService).not_to receive(:new)
      action.call(item: item, context: context, action: :update)
    end
  end
end
