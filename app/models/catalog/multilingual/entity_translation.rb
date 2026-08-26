# frozen_string_literal: true
module Catalog
  module Multilingual
    class EntityTranslation
      attr_reader :translation_context, :entity_id, :entity_type, :language

      def initialize(entity_id, entity_type, language)
        @entity_id = entity_id
        @entity_type = entity_type
        @language = language
        set_translation_context
      end

      def translated_name(entity_name)
        return entity_name unless entity_name.eql?(translated_values['name'])
        translation_context.vc_string_01.presence || entity_name
      end

      def translated_label(field_name, field_label)
        translated_values.dig('custom_fields', field_name, 'label', field_label).presence || field_label
      end

      def translated_choice(field_name, choice)
        translated_values.dig('custom_fields', field_name, 'choices', choice).presence || choice
      end

      def translated_values
        translation_context&.translated_values || {}
      end

      def set_translation_context
        @translation_context = ::MultiLingual::TranslatedFieldData.where(entity_id: entity_id, entity_type: entity_type, language: language).first
        ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(@translation_context, language) if !@translation_context.nil?
        @translation_context
      end
    end
  end
end
