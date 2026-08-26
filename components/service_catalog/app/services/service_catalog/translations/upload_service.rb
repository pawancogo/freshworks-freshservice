# frozen_string_literal: true
module ServiceCatalog
  module Translations
    class UploadService < ApplicationService
      include ServiceCatalog::TranslationConstants

      def initialize(parsed_yaml_data:, language_entity:)
        @parsed_yaml_data = parsed_yaml_data
        @language_entity = language_entity
        @language_code = @language_entity.language
        @error_hash = {}
      end

      def call
        process_ws_category_translation
        process_catalog_items_translation
        process_shared_fields_translation
      end

      def attachment_errors
        error_hash
      end

      private

      attr_reader :parsed_yaml_data, :language_code, :language_entity, :error_hash

      def process_ws_category_translation
        return unless parsed_yaml_data.key?(SERVICE_CATEGORIES)
        add_error(SERVICE_CATEGORIES, INVALID_DATA) && return unless valid_hash_data?(parsed_yaml_data[SERVICE_CATEGORIES])
        ws_category_obj = language_entity.translated_catalog_categories || language_entity.build_translated_catalog_categories(workspace_id: Workspace.current.display_id, language: language_code, entity_id: language_entity.id)
        ws_category_obj.translated_values = escape_hsh(parsed_yaml_data[SERVICE_CATEGORIES])
        ws_category_obj.outdated = false
        ws_category_obj.save
      end

      def process_catalog_items_translation
        return unless valid_service_item_hash?
        parsed_yaml_data[SERVICE_ITEMS].each do |display_id, catalog_item_hsh|
          next unless valid_hash_structure?(display_id, catalog_item_hsh)
          item = Workspace.current.catalog_items.active.find_by(display_id: display_id.to_i)
          next unless item
          translation_obj = fetch_translation_object(item)
          add_attachment_token(catalog_item_hsh, item)
          translation_obj.translated_values = escape_translation_hsh(catalog_item_hsh)
          translation_obj.outdated = false
          translation_obj.save
        end
      end

      def process_shared_fields_translation
        reference_form = Workspace.current.service_catalog_reference_form
        return unless reference_form.present? && valid_shared_fields_hash?
        shared_fields_translation_obj = fetch_shared_fields_translation_object(reference_form)
        existing_values = shared_fields_translation_obj.translated_values || {}
        incoming_values = escape_shared_fields_hash(parsed_yaml_data[SHARED_FIELDS]) || {}
        # Partial uploads carry only a subset of shared-field keys. The download builder always
        # emits the complete inner block (label/placeholder/choices/translated_content) for every
        # field it includes, so a top-level merge is sufficient to preserve sibling shared fields
        # that were translated previously and are absent from this YAML (FS-360482).
        shared_fields_translation_obj.translated_values = existing_values.merge(incoming_values)
        shared_fields_translation_obj.outdated = false
        shared_fields_translation_obj.save
      end

      def valid_shared_fields_hash?
        return unless parsed_yaml_data.key?(SHARED_FIELDS)
        unless parsed_yaml_data[SHARED_FIELDS].is_a?(Hash)
          add_error(SHARED_FIELDS, REQUIRED_KEY)
          return false
        end
        unless valid_custom_field_structure?(parsed_yaml_data[SHARED_FIELDS])
          add_error(SHARED_FIELDS, INVALID_DATA)
          return false
        end
        true
      end

      def valid_service_item_hash?
        return unless parsed_yaml_data.key?(SERVICE_ITEMS)
        unless parsed_yaml_data[SERVICE_ITEMS].is_a?(Hash)
          add_error(SERVICE_ITEMS, REQUIRED_KEY)
          return false
        end
        true
      end

      def add_error(key, error_key)
        error_hash[key] ||= []
        error_hash[key] << error_key
      end

      def valid_hash_data?(value)
        value.is_a?(Hash) && value.all? { |text, translated_text| string_value?(text) && string_value?(translated_text) }
      end

      def valid_hash_structure?(display_id, translated_hash)
        valid_data = true
        unless translated_hash.is_a?(Hash)
          add_error(display_id, INVALID_DATA)
          return false
        end
        REQUIRED_FIELDS_IN_YAML.each do |key|
          unless translated_hash[key].is_a?(String)
            add_error(display_id, "#{key} - #{REQUIRED_KEY}")
            valid_data = false
          end
        end
        if translated_hash.key?(CUSTOM_FIELDS)
          unless translated_hash[CUSTOM_FIELDS].is_a?(Hash) && valid_custom_field_structure?(translated_hash[CUSTOM_FIELDS])
            add_error(display_id, "#{CUSTOM_FIELDS} - #{INVALID_DATA}")
            valid_data = false
          end
        end
        valid_data
      end

      def valid_custom_field_structure?(custom_fld_hash)
        custom_fld_hash.each do |_fld_display_name, fld_hsh|
          return false unless fld_hsh.is_a?(Hash)
          fld_hsh.keys.each do |key|
            if CUSTOM_FIELD_PROPERTIES_BY_VALUES.key?(key)
              return false unless valid_data_format?(key, fld_hsh[key])
            end
          end
        end
        true
      end

      def escape_translation_hsh(item_hsh)
        item_hsh.keys.each do |key|
          item_hsh[key] = escape_string(item_hsh[key]) if DEFAULT_KEYS_TO_BE_UNESCAPED.include?(key)
        end
        return item_hsh unless item_hsh.key?(CUSTOM_FIELDS)
        item_hsh[CUSTOM_FIELDS].each do |_fld_display_name, fld_hsh|
          fld_hsh.keys.each do |key|
            fld_hsh[key] = escape_hsh(fld_hsh[key]) if CUSTOM_FIELD_KEYS_TO_BE_UNESCAPED.include?(key)
          end
        end
        item_hsh
      end

      def escape_shared_fields_hash(shared_field_hash)
        shared_field_hash.each do |_fld_display_name, fld_hsh|
          fld_hsh.each_key do |key|
            fld_hsh[key] = escape_hsh(fld_hsh[key]) if CUSTOM_FIELD_KEYS_TO_BE_UNESCAPED.include?(key)
          end
        end
      end

      def string_value?(value)
        value.is_a?(String)
      end

      def valid_data_format?(key, fld_hash)
        case key
        when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:label], CUSTOM_FIELD_PROPERTIES_BY_KEYS[:placeholder]
          valid_hash_data?(fld_hash) && fld_hash.length == 1
        when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:choices]
          valid_hash_data?(fld_hash) && fld_hash.length >= 1
        when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:content], CUSTOM_FIELD_PROPERTIES_BY_KEYS[:translated_content]
          string_value?(fld_hash)
        end
      end

      # Re-contruct Img tag, based on the file name present in attachment_file_name
      # Validation to check, whether attachments belong to the particular item that been processed.
      def add_attachment_token(translated_hash, catalog_item)
        token_hsh = {}
        Nokogiri::HTML.fragment(catalog_item.description).css('img').each do |img_tag|
          token_hsh[img_tag['data-id']] = img_tag['src'].match(/\?token=([^&]+)/)[1] if img_tag['src'] && img_tag['data-id']
        end
        translated_content = Nokogiri::HTML.fragment(translated_hash['translated_description'])
        translated_content.css('img').each do |img_tag|
          img_tag['src'] = img_tag['src'].gsub('?token=', "?token=#{token_hsh[img_tag['data-id']]}")
        end
        translated_hash['translated_description'] = translated_content.to_html
      end

      def fetch_translation_object(item)
        obj = item.translations.where(workspace_id: item.workspace_id, language: language_code, language_mapping_id: language_entity.id)
        obj.present? ? obj.first : item.translations.new(workspace_id: item.workspace_id, language: language_code, language_mapping_id: language_entity.id)
      end

      def fetch_shared_fields_translation_object(reference_form)
        obj = Workspace.current.translations.where(entity_id: reference_form.id, entity_type: SHARED_FIELDS_ENTITY, language: language_code, language_mapping_id: language_entity.id)
        obj.present? ? obj.first : Workspace.current.translations.new(entity_id: reference_form.id, entity_type: SHARED_FIELDS_ENTITY, workspace_id: Workspace.current.display_id, language: language_code, language_mapping_id: language_entity.id)
      end

      def escape_string(string)
        ::MultiLingual::BaseTranslation.escape_string_value(string)
      end

      def escape_hsh(hsh)
        hsh.transform_keys { |key| escape_string(key) }.transform_values { |value| escape_string(value) }
      end
    end
  end
end
