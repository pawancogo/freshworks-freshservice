# frozen_string_literal: true

module MultiLingual
  class BaseTranslation
    attr_reader :translation_context, :entity_type

    def initialize(entity_type: type)
      @entity_type = entity_type
      set_translation_context
    end

    def translated_values
      raise ActiveRecord::RecordNotFound unless valid_translation_context?
      translation_context.translated_values
    end

    def string_column01
      raise ActiveRecord::RecordNotFound unless valid_translation_context?
      translation_context.vc_string_01.presence
    end

    def string_column02
      raise ActiveRecord::RecordNotFound unless valid_translation_context?
      translation_context.vc_string_02.presence
    end

    # Only these special chars are escaped when values passed from frontend.
    def self.unescape_string_value(string)
      string.gsub('&amp;', '&').gsub('&lt;', '<').gsub('&gt;', '>')
    end

    def self.escape_string_value(string)
      string.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
    end

    private

    def scoper
      Account.current.translations.translations_for_entity(entity_type, I18n.locale)
    end

    def language_scoper(language)
      Account.current.translations.translations_for_entity(entity_type, language)
    end

    def set_translation_context
      raise NotImplementedError, 'This method must be implemented by subclasses'
    end

    def valid_translation_context?
      translation_context.present?
    end
  end
end
