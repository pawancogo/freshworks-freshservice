# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Change::SurveyRiskPolicyService, type: :model do
  let(:survey_id) { 'risk-survey-1' }

  describe '#update_risk_settings' do
    subject(:service) { described_class.new(survey_id) }

    it 'calls Change::RiskSurveyService with correct params' do
      expect(Change::RiskSurveyService).to receive(:call).with(
        action: :update_risk_settings,
        params: {
          survey_id: survey_id,
          risk_settings: { associated_policy_ids: %w[1 2 3] }
        }
      ).and_return({ id: survey_id })

      result = service.update_risk_settings(%w[1 2 3])
      expect(result).to be(true)
    end

    it 'returns false when survey_id is blank' do
      blank_service = described_class.new(nil)
      expect(Change::RiskSurveyService).not_to receive(:call)

      expect(blank_service.update_risk_settings(%w[1])).to be(false)
    end

    it 'returns false when response indicates failure' do
      allow(Change::RiskSurveyService).to receive(:call).and_return({ success: false })

      expect(service.update_risk_settings(%w[1])).to be(false)
    end

    it 'returns true when response has no success: false key' do
      allow(Change::RiskSurveyService).to receive(:call).and_return({ id: survey_id, name: 'Test' })

      expect(service.update_risk_settings(%w[1])).to be(true)
    end

    it 'wraps scalar policy_ids in an array' do
      expect(Change::RiskSurveyService).to receive(:call).with(
        action: :update_risk_settings,
        params: hash_including(risk_settings: { associated_policy_ids: ['42'] })
      ).and_return({})

      service.update_risk_settings('42')
    end

    it 'rescues errors and returns false' do
      allow(Change::RiskSurveyService).to receive(:call).and_raise(StandardError, 'connection refused')

      expect(service.update_risk_settings(%w[1])).to be(false)
    end
  end
end
