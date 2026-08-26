# frozen_string_literal: true

module ReferenceForm
  class PrepopulationFieldTypeValidator
    attr_reader :type, :prepopulation_value, :error

    PREPOPULATION_SUPPORTED_FIELDS = ::Set['custom_text', 'custom_paragraph', 'custom_rich_text',
                                         ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph],
                                         ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
                                         ::Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]]

    ERROR_TYPES = {
      unsupported_field: :invalid_pre_population_field,
      unsupported_value: :invalid_pre_population_value,
      multiple_values: :multiple_placeholders_not_allowed
    }.freeze
    def initialize(prepopulation_value, type)
      @prepopulation_value = prepopulation_value
      @type = type
      @error = nil
    end

    def valid?
      return true if prepopulation_value.blank?
      unless PREPOPULATION_SUPPORTED_FIELDS.include?(type)
        @error = ERROR_TYPES[:unsupported_field]
        return false
      end
      unless valid_placeholder_format?
        @error = ERROR_TYPES[:unsupported_value]
        return false
      end
      if multiple_placeholders?
        @error = ERROR_TYPES[:multiple_values]
        return false
      end
      true
    end

    def multiple_placeholders?
      prepopulation_value.to_s.scan(/\{\{requester\.\w+}}/).size > 1
    end

    def valid_placeholder_format?
      placeholder_pattern = /\A(\{\{requester\.\w+}}\s*)+\z/
      prepopulation_value.to_s.match?(placeholder_pattern)
    end
  end
end
