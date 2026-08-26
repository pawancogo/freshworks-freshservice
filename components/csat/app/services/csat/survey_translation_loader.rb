# frozen_string_literal: true

module Csat
  class SurveyTranslationLoader < ::ApplicationService
    include SurveyServHelper

    attr_reader :language, :key, :account_id

    def initialize(language:, key:)
      @language = language
      @key = key
      @account = Account.current
      @account_id = @account.id
    end

    def call
      get_translation(language, key)
    end

    def get_translation(user_language, key)
      return fallback_to_default(key) if user_language.blank?

      language = survey_serv_language_for(user_language)
      return fallback_to_default(key) if language.blank?

      translations = fetch_language_translations(language)
      translated_value = translations[key.to_s]
      return translated_value if translated_value.present? && translated_value != key.to_s

      fallback_to_default(key)
    end

    private

    def survey_serv_language_for(user_lang)
      Constants::SURVEY_SERV_LANAGUAGE_MAP.fetch(user_lang, user_lang).to_s.downcase
    end

    def fetch_language_translations(language)
      redis_key = Redis::RedisKeys::SURVEYSERV_TRANSLATIONS % { language: language }
      return JSON.parse(BaseRedis.get_key(redis_key)) if BaseRedis.key_exists?(redis_key)
      BaseRedis.set_key_and_expiry(redis_key, load_language_from_api(language).to_json, 24.hours.to_i)
      JSON.parse(BaseRedis.get_key(redis_key))
    end

    def load_language_from_api(language)
      ::Csat::SurveyService.call(action: :load_survey_translation, params: { language: language })
    end

    def fallback_to_default(key)
      key
    end
  end
end
