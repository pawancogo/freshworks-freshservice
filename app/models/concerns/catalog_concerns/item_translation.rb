# frozen_string_literal: true
module CatalogConcerns
  module ItemTranslation
    def translated_name
      return name unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translated_name || name
    end

    def translated_short_description
      return short_description unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translated_short_description || short_description
    end

    def translated_description
      return description unless ::MultiLingual::TranslationService.should_translate?
      translation_context.translated_description || description
    end

    def get_translation(user_language: language)
      translation_loaded? ? translations.first : translations.for_language(user_language).first
    end

    def translation_context
      @translation_context ||= Catalog::MultiLingual::ItemTranslation.new(item: self)
    end

    # for the list API, the translations are preloaded for the user language
    # if apply where condition in set_translation_context again it will trirgger another query
    # use this method before loading the translations again for the user lanugage
    def translation_loaded?
      association(:translations).loaded?
    end
  end
end
