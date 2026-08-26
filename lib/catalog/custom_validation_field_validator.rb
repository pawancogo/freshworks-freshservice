# frozen_string_literal: true

module Catalog
  class CustomValidationFieldValidator
    CUSTOM_VALIDATION_KEYS = %w[validation_constraint validation_error_message validation_type].freeze
    MAX_VALIDATION_ERROR_MESSAGE_LENGTH = 255
    MAX_CUSTOM_VALIDATION_FIELDS_LIMIT = 15
    MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT = 10

    attr_reader :field, :error

    # @param field [Hash] Field definition hash
    def initialize(field)
      @field = field.with_indifferent_access
      @error = nil
    end

    def valid?
      # Only validate if custom validation keys are present
      return true unless validation_keys_present?

      validate_field_type_support &&
        validate_error_message
    end

    def field_label
      field_options = @field['field_options'] || {}
      if content_field?
        field_options['content_name']
      else
        @field['label']
      end
    end

    private

    def validation_keys_present?
      field_options = @field['field_options'] || {}
      CUSTOM_VALIDATION_KEYS.any? { |key| field_options[key].present? }
    end

    def formula_field?
      @field.dig('field_options', 'formula') == 'true'
    end

    def content_field?
      @field['type'] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
    end

    def validate_field_type_support
      # Formula fields are not supported for custom validation
      return set_unsupported_error if formula_field?

      field_type = Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[@field['type'].to_i]
      return true if field_type.blank?

      return true if Catalog::ItemFormField::CUSTOM_VALIDATION_FIELD_TYPES_SUPPORTED.include?(field_type.to_s)

      set_unsupported_error
    end

    def set_unsupported_error
      @error = {
        type: :custom_validation_not_supported,
        params: { field_label: field_label }
      }
      false
    end

    def validate_error_message
      field_options = @field['field_options'] || {}
      validation_error_message = field_options['validation_error_message']

      # Check if error message is blank
      if validation_error_message.blank?
        @error = {
          type: :validation_error_message_required,
          params: { field_label: field_label }
        }
        return false
      end

      # Check if error message length exceeds maximum
      if validation_error_message.length > MAX_VALIDATION_ERROR_MESSAGE_LENGTH
        @error = {
          type: :validation_error_message_length_exceeded,
          params: { field_label: field_label }
        }
        return false
      end

      true
    end
  end
end
