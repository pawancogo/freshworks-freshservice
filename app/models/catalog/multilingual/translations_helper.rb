# frozen_string_literal: true
module Catalog
  module Multilingual
    module TranslationsHelper
      def get_item_translated_value(item_id, value, translation_cache, locale = I18n.locale)
        return value unless ::MultiLingual::TranslationService.should_translate?
        return value if item_id.nil?
        translation_cache[item_id] ||= fetch_translations(item_id, locale)

        return value if translation_cache[item_id].translation_context.blank?
        translation_cache[item_id].translated_name(value) || value
      end

      private

      def fetch_translations(item_id, locale)
        Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', locale)
      end
    end
  end
end
