# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::RiskSurveyService, type: :service do
  let(:service) { described_class.new(action: :list, params: {}) }

  describe '#payload_with_user_privileges' do
    it 'adds module: risk to the payload' do
      payload = service.payload_with_user_privileges
      expect(payload[:module]).to eq('risk')
      expect(payload[:account_id]).to eq(@account.id)
    end

    it 'preserves base payload keys from parent' do
      payload = service.payload_with_user_privileges
      expect(payload).to have_key(:is_user_authenticated)
      expect(payload).to have_key(:sub)
    end
  end

  describe '#survey_serv_claims' do
    it 'adds module: risk to the claims' do
      claims = service.send(:survey_serv_claims)
      expect(claims[:module]).to eq('risk')
      expect(claims[:account_id]).to eq(@account.id)
    end

    it 'preserves base claim keys from parent' do
      claims = service.send(:survey_serv_claims)
      expect(claims[:is_user_authenticated]).to be(true)
      expect(claims[:has_edit_privilege]).to be(true)
    end
  end

  describe '#headers' do
    it 'merges ss-module: risk into headers' do
      result = service.send(:headers)
      expect(result['ss-module']).to eq('risk')
      expect(result).to have_key('ss-workspace-id')
    end
  end

  describe '#module_type' do
    it 'returns :risk' do
      expect(service.module_type).to eq(:risk)
    end
  end

  describe '#survey_module' do
    it 'resolves to risk from MODULE_CONFIG' do
      expect(service.survey_module).to eq('risk')
    end
  end

  describe '#privileges_map' do
    it 'resolves to RISK_SURVEY_PRIVILEGES_MAP from MODULE_CONFIG' do
      expect(service.privileges_map).to eq(Csat::Constants::RISK_SURVEY_PRIVILEGES_MAP)
    end

    it 'includes risk-specific privilege keys' do
      expect(service.privileges_map.keys).to include('Create', 'View', 'Update', 'Delete')
    end
  end
end
