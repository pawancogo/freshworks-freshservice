# frozen_string_literal: true

module AuditLog
  module Transformers
    module Csat
      module SurveyTranslationHelper
        def translate_field(key, user_language)
          ::Csat::SurveyTranslationLoader.new(language: user_language, key: key).call
        end
      end
    end
  end
end
