# frozen_string_literal: true
module Catalog
  module SharedFieldsMultiLingual
  class SharedFieldsTranslations
    def shared_fields_translation_context(translation_context, language)
      merge_shared_fields_context(translation_context, language) if translation_context.respond_to?('workspace_id') && translation_context.workspace_id.present?
      translation_context
    end

    private

    def merge_shared_fields_context(translation_context, language)
      shared_fields_translations = get_shared_fields_translations(translation_context, language)
      shared_fields_translated_hash = shared_fields_translations.translated_values unless shared_fields_translations.nil?
      custom_fields_translated_hash = translation_context.translated_values['custom_fields']
      merge_translated_hashes(shared_fields_translated_hash, custom_fields_translated_hash) unless shared_fields_translated_hash.nil? || custom_fields_translated_hash.nil?
      translation_context
    end

    # get the shared fields translations from DB as json
    def get_shared_fields_translations(translation_context, language)
      reference_form = Workspace.find_by(display_id: translation_context.workspace_id).service_catalog_reference_form
      shared_fields_translations = ::MultiLingual::TranslatedFieldData.where(entity_id: reference_form.id, entity_type: ServiceCatalog::TranslationConstants::SHARED_FIELDS_ENTITY, language: language).first
      shared_fields_translations
    end

    # custom fields and shared fields
    def merge_translated_hashes(shared_fields_translated_hash, custom_fields_translated_hash)
      custom_fields_translated_hash.each do |_fld_display_name, custom_fld_hsh|
        shared_field_translated = shared_fields_translated_hash[_fld_display_name]
        shared_field_translated.present? && custom_fields_translated_hash[_fld_display_name] = merge_translated_field(custom_fld_hsh, shared_field_translated)
      end
      add_new_shared_field_entries(shared_fields_translated_hash, custom_fields_translated_hash)
    end

    # individual field hash
    def merge_translated_field(destination, src)
      destination.each { |key, val| ((key == 'translated_content') ? (val.blank? && destination[key] = src[key]) : val.each { |nest_key, nest_val| nest_val.blank? && src[key].present? && src[key][nest_key].present? && destination[key][nest_key] = src[key][nest_key] }) if key != 'content' }
      merge_shared_fields_content(src, destination)
      destination
    end

    # shared fields added and linked recently
    def add_new_shared_field_entries(src, destination)
      src.each do |_fld_display_name, fld_hsh|
        destination[_fld_display_name].nil? && destination[_fld_display_name] = fld_hsh
      end
    end

    # shared fields translation might have updated recently
    def merge_shared_fields_content(src, destination)
      src.each do |key, val|
        next if key == 'content'
        if key == 'translated_content'
          destination['content'] != src['content'] && destination[key] = src[key]
        else
          val.each { |nest_key, _nest_val| destination[key].present? && destination[key][nest_key].nil? && destination[key][nest_key] = src[key][nest_key] }
        end
      end
    end
  end
  end
end
