# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::Csat::SurveyTranslationHelper do
  include ApiV2Helper

  let(:dummy_class) do
    Class.new do
      include AuditLog::Transformers::Csat::SurveyTranslationHelper
    end.new
  end

  describe '#translate_field' do
    let(:key) { 'survey_question' }
    let(:language) { 'fr' }
    let(:expected_translation) { 'Question du sondage' }

    it 'calls Csat::SurveyTranslationLoader with correct arguments and returns the translation' do
      loader_instance = instance_double(::Csat::SurveyTranslationLoader)
      expect(::Csat::SurveyTranslationLoader).to receive(:new)
        .with(language: language, key: key)
        .and_return(loader_instance)

      expect(loader_instance).to receive(:call).and_return(expected_translation)

      result = dummy_class.translate_field(key, language)
      expect(result).to eq(expected_translation)
    end
  end
end
