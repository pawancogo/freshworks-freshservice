# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ContractActions::Change::SurveyRiskPolicyPreAction, type: :service do
  subject(:action) { described_class.new }

  describe '#call' do
    let(:context) { {} }

    it 'captures survey_id into context when item responds to survey_id' do
      item = double('RiskPolicy', survey_id: 'survey-123')
      action.call(item: item, context: context)
      expect(context[:previous_survey_id]).to eq('survey-123')
    end

    it 'sets nil when item does not respond to survey_id' do
      item = double('GenericPolicy')
      action.call(item: item, context: context)
      expect(context[:previous_survey_id]).to be_nil
    end

    it 'sets nil when item is nil (create case)' do
      action.call(item: nil, context: context)
      expect(context[:previous_survey_id]).to be_nil
    end

    it 'captures nil when survey_id is nil' do
      item = double('RiskPolicy', survey_id: nil)
      action.call(item: item, context: context)
      expect(context[:previous_survey_id]).to be_nil
    end
  end
end
