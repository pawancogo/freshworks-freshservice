# frozen_string_literal: true

module ServiceCatalog
  module Translations
    module SharedFieldsTranslations
    class SharedFieldsDownloadBuilder
      include ServiceCatalog::TranslationConstants
      include ServiceCatalog::Translations::TranslationUtils

      def initialize(download_type:, language_code:, language_entity:)
        @download_type = download_type
        @language_code = language_code
        @language_entity = language_entity
      end

      def build
        { SHARED_FIELDS: build_shared_fields_hash }
      end

      private

      attr_reader :download_type, :language_code, :language_entity

      def build_shared_fields_hash
        reference_form = Workspace.current.service_catalog_reference_form
        return {} if reference_form.nil?

        shared_fields_translations = shared_fields_scoper(reference_form)
        return {} if shared_fields_translations.blank?

        shared_fields_translations.each do |_fld_display_name, fld_hsh|
          fld_hsh.each_key do |key|
            fld_hsh[key] = unescape_hsh(fld_hsh[key]) if CUSTOM_FIELD_KEYS_TO_BE_UNESCAPED.include?(key)
          end
        end

        shared_fields_translations
      end

      def shared_fields_scoper(reference_form)
        case download_type
        when DOWNLOAD_TYPE_ID_BY_KEY[:master_download]
          make_shared_fields_translations(reference_form)
        when DOWNLOAD_TYPE_ID_BY_KEY[:download_translations_by_language]
          fetch_translated_data(reference_form)
        when DOWNLOAD_TYPE_ID_BY_KEY[:download_outdated_data]
          fetch_outdated_data(reference_form)
        end
      end

      def make_shared_fields_translations(reference_form)
        shared_fields = reference_form.flat_visible_fields
        return {} if shared_fields.blank?

        shared_fields.each_with_object({}) do |field, hash|
          hash[field.multilingual_display_name] = shared_field_hash(field)
        end
      end

      def fetch_translated_data(reference_form)
        translated_data = Workspace.current.translations.find_by(
          entity_id: reference_form.id,
          entity_type: SHARED_FIELDS_ENTITY,
          language: language_code,
          language_mapping_id: language_entity.id
        )
        shared_fields = make_shared_fields_translations(reference_form)
        merge_shared_fields_context(shared_fields, translated_data)
      end

      def fetch_outdated_data(reference_form)
        outdated_data = Workspace.current.translations.find_by(
          entity_id: reference_form.id,
          entity_type: SHARED_FIELDS_ENTITY,
          language: language_code,
          language_mapping_id: language_entity.id,
          outdated: true
        )
        return if outdated_data.nil?

        shared_fields = make_shared_fields_translations(reference_form)
        merge_shared_fields_context(shared_fields, outdated_data)
      end

      def merge_shared_fields_context(shared_fields_translations, translation_data)
        translated_values = translation_data&.translated_values
        return shared_fields_translations if translated_values.blank?
        shared_fields_translations.each do |fld_name, fld_hsh|
          fld_translation = translated_values[fld_name.to_s]
          next if fld_translation.blank?

          shared_fields_translations[fld_name] =
            merge_translated_content(fld_hsh, fld_translation)
        end
        shared_fields_translations
      end

      def merge_translated_content(dest, src)
        return src if dest.nil?

        dest.each do |sym_key, val|
          key = sym_key.to_s
          if key.in?(%w[translated_content content])
            dest[sym_key] = src[key]
          elsif val.is_a?(Hash)
            val.each do |nested_key, nested_val|
              dest[sym_key][nested_key] = src[key][nested_key] if nested_val.blank? && src[key]&.key?(nested_key)
            end
          end
        end
        dest
      end

      def shared_field_hash(field)
        if field.content_field?
          construct_content_field(field)
        else
          h = { label: { field.label => '' } }
          h[:placeholder] = { field.placeholder => '' } if field.placeholder.present?
          h[:choices] = field_choices_template(field) if populate_fld_chocies?(field)
          h
        end
      end
    end
    end
  end
end
