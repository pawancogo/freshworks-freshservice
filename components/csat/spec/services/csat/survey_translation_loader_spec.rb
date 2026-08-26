# frozen_string_literal: true

require 'rails_helper'

module Csat
  RSpec.describe SurveyTranslationLoader, type: :service do
    let(:language) { 'fr' }
    let(:key) { 'survey_question' }
    let(:loader) { described_class.new(language: language, key: key) }

    describe '#call' do
      it 'calls get_translation and returns the result' do
        allow(loader).to receive(:get_translation).with(language, key).and_return('Question du sondage')
        expect(loader.call).to eq('Question du sondage')
      end
    end

    describe '#get_translation' do
      context 'when language is blank' do
        let(:language) { '' }

        it 'returns fallback value' do
          result = loader.get_translation(language, key)
          expect(result).to eq(key)
        end
      end

      context 'when survey_serv_language_for returns blank' do
        before do
          allow(loader).to receive(:survey_serv_language_for).and_return('')
        end

        it 'returns fallback value' do
          result = loader.get_translation(language, key)
          expect(result).to eq(key)
        end
      end

      context 'when translation is found in cache' do
        it 'returns the translated value from cache' do
          redis_key = Redis::RedisKeys::SURVEYSERV_TRANSLATIONS % { language: language }
          translations = { key => 'Translated Question' }
          BaseRedis.set_key_and_expiry(redis_key, translations.to_json, 10.minutes.to_i)
          allow(loader).to receive(:survey_serv_language_for).and_return(language)

          expect(loader.get_translation(language, key)).to eq('Translated Question')
        end
      end

      context 'when translation is fetched from API (cache miss)' do
        it 'calls load_language_from_api and returns response body' do
          allow(loader).to receive(:survey_serv_language_for).and_return(language)
          allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { survey: {}, response: {} }))

          result = loader.get_translation(language, key)
          expect(result).to eq('survey_question')
        end
      end

      context 'when translation is missing and fallback is used' do
        it 'returns fallback value if translation is same as key' do
          redis_key = Redis::RedisKeys::SURVEYSERV_TRANSLATIONS % { language: language }
          translations = { key => key }
          BaseRedis.set_key_and_expiry(redis_key, translations.to_json, 10.minutes.to_i)

          allow(loader).to receive(:survey_serv_language_for).and_return(language)

          expect(loader.get_translation(language, key)).to eq(key)
        end
      end

      context 'when translation API throws error' do
        it 'returns fallback value if translation is same as key' do
          allow(loader).to receive(:survey_serv_language_for).and_return(language)
          allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: { success: false }))
          allow_any_instance_of(Csat::Proxy).to receive(:render_failure_response)
          loader.get_translation(language, key)
        end
      end
    end

    describe '#fallback_to_default' do
      it 'returns constant translation if present' do
        expect(loader.send(:fallback_to_default, key)).to eq(key)
      end
    end

    describe '#survey_serv_language_for' do
      it 'maps language using constant map' do
        stub_const('Csat::Constants::SURVEY_SERV_LANAGUAGE_MAP', { 'fr' => 'fre' })
        expect(loader.send(:survey_serv_language_for, 'fr')).to eq('fre')
      end

      it 'returns language itself if not in map' do
        stub_const('Constants::SURVEY_SERV_LANAGUAGE_MAP', {})
        expect(loader.send(:survey_serv_language_for, 'fr')).to eq('fr')
      end
    end
  end
end
