# frozen_string_literal: true
module Translations
  module DownloadHelper
    include ServiceCatalog::TranslationConstants

    def valid_item_translation_structure?(response, item)
      valid = true
      required_keys.each do |key|
        valid = valid && response.key?(key) && response[key].is_a?(String)
      end
      valid = valid && valid_custom_field_structure(response[:custom_fields], item) if response.key?(:custom_fields)
      valid
    end

    def valid_custom_field_structure(custom_fld_hash, item)
      valid_hash = custom_fld_hash.keys.eql?(item.flat_fields.map { |fld| fld.multilingual_display_name } )
      return false unless valid_hash
      custom_fld_hash.each do |_fld_display_name, fld_hsh|
       return false unless fld_hsh.is_a?(Hash)
       fld_hsh.keys.each do |key|
         return false unless custom_field_keys.include?(key)
         return false unless valid_custom_data?(key, fld_hsh[key])

       end
     end
      true
    end

    def required_keys
      %w(name translated_name short_description translated_short_description description translated_description)
    end

    def custom_field_keys
      %w(label placeholder choices content translated_content)
    end

    def valid_hash_value?(value)
      value.is_a?(Hash) && value.all? { |text, translated_text| str_value?(text) && str_value?(translated_text) }
    end

    def str_value?(value)
      value.is_a?(String)
    end

    def valid_custom_data?(key, fld_hash)
      case key.to_s
      when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:label], CUSTOM_FIELD_PROPERTIES_BY_KEYS[:placeholder]
        valid_hash_value?(fld_hash) && fld_hash.length == 1
      when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:choices]
        valid_hash_value?(fld_hash) && fld_hash.length >= 1
      when CUSTOM_FIELD_PROPERTIES_BY_KEYS[:content], CUSTOM_FIELD_PROPERTIES_BY_KEYS[:translated_content]
        str_value?(fld_hash)
      end
    end
  end
end
