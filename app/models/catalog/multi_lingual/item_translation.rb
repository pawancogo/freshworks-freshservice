# frozen_string_literal: true
module Catalog
  module MultiLingual
    class ItemTranslation < ::MultiLingual::BaseTranslation
      attr_reader :item, :user_language

      # adding this comment since vc_string_01, vc_string_02 are existing column names
      # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      COLUMN_MAPPING = {
        translated_name: :vc_string_01,
        translated_short_description: :vc_string_02
      }.freeze
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
      ITEM_ENTITY_TYPE = 'Catalog::Item'

      def initialize(item: catalog_item, language: I18n.locale)
        @item = item
        @user_language = language
        super(entity_type: ITEM_ENTITY_TYPE)
      end

      def string_column01
        super rescue nil
      end
      alias translated_name string_column01

      def string_column02
        super rescue nil
      end
      alias translated_short_description string_column02

      def translated_description
        translated_values['translated_description'].presence rescue nil
      end

      def translate_field_label(field)
        translated_values['custom_fields'].dig(field.multilingual_display_name, 'label', field.label).presence rescue nil
      end

      def translate_field_placeholder(field)
        translated_values['custom_fields'].dig(field.multilingual_display_name, 'placeholder', field.placeholder).presence rescue nil
      end

      def translate_field_choice(field, value)
        translated_values['custom_fields'].dig(field.multilingual_display_name, 'choices', value).presence rescue nil
      end

      def translate_content_field_label(field)
        translated_values['custom_fields'].dig(field.multilingual_display_name, 'translated_content').presence rescue nil
      end

      class << self
        def load_translations_excluding_fields(items: , user_language: I18n.locale)
          return unless ::MultiLingual::TranslationService.should_translate?
          preload_translations_excluding_fields(items, user_language)
        end

        def preload_translations_excluding_fields(items, language)
          ActiveRecord::Associations::Preloader.new(records: Array(items), associations: :translations,
            scope: ::MultiLingual::TranslatedFieldData.translations_for_entity(ITEM_ENTITY_TYPE, language)
              .select(columns_without_fields)).call
        end

        def columns_without_fields
          [:entity_id, :entity_type, COLUMN_MAPPING[:translated_name], COLUMN_MAPPING[:translated_short_description]]
        end
      end

      private

      def set_translation_context
        @translation_context = item.get_translation(user_language: user_language)
        ::Catalog::SharedFieldsMultiLingual::SharedFieldsTranslations.new().shared_fields_translation_context(@translation_context, user_language) if !@translation_context.nil?
        @translation_context
      end
    end
  end
end
