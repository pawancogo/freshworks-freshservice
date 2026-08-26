# frozen_string_literal: true
module ReferenceFormConcerns
  module Translation
    extend ActiveSupport::Concern

    include MultiLingual::OutdateTranslations

    included do
      attr_accessor :old_field_hash
    end

    def translation_context
      @translation_context ||= SharedFieldTranslationContext.new(self)
    end

    def remove_translations
      @translation_context = nil
      super
    end

    def language_mapping_mod_type
      Catalog::ItemConstants::SERVICE_CATALOG
    end

    def translation_scoper
      workspace.translations.where(entity_type: self.class.name)
    end

    def translation_attrs_modified?(field)
      field_changed = %i[label choices placeholder deleted].any? do |attr|
        old_field_hash[attr] != field.send(attr)
      end

      option_changed = %w[content_name].any? do |option|
        old_field_hash[:field_options][option] != field.field_options[option]
      end

      field_changed || option_changed
    end

    class SharedFieldTranslationContext
      def initialize(reference_form, language = I18n.locale)
        @translation_data = ::MultiLingual::TranslatedFieldData.where(
          entity_id: reference_form.id,
          entity_type: reference_form.class.name,
          language: language
        ).first
      end

      def translate_field_label(field)
        custom_fields.dig(field.multilingual_display_name, 'label', field.label).presence rescue nil
      end

      def translate_content_field_label(field)
        custom_fields.dig(field.multilingual_display_name, 'translated_content').presence rescue nil
      end

      def translate_field_placeholder(field)
        custom_fields.dig(field.multilingual_display_name, 'placeholder', field.placeholder).presence rescue nil
      end

      def translate_field_choice(field, value)
        custom_fields.dig(field.multilingual_display_name, 'choices', value).presence rescue nil
      end

      private

      def custom_fields
        @custom_fields ||= @translation_data&.translated_values&.dig('custom_fields') || {}
      end
    end
  end
end
