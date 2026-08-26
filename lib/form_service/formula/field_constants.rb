# frozen_string_literal: true

module FormService
  module Formula
    module FieldConstants
      ERROR_TYPES = {
        type_immutable: :formula_field_type_immutable,
        expression_blank: :expression_cannot_be_blank,
        invalid_operand: :invalid_operand,
        placeholder_not_empty: :formula_field_placeholder_must_be_empty,
        cannot_be_mandatory: :formula_field_cannot_be_mandatory,
        expression_evaluation_failed: :expression_evaluation_failed,
        expression_rate_limit: :expression_rate_limit,
        expression_invalid: :expression_invalid
      }.freeze

      SUPPORTED_FIELD_TYPES = %w[
        custom_text
        custom_decimal
        custom_big_number
        custom_checkbox
        custom_date_time
        custom_date
      ].freeze

      # Numeric field type codes that can be used as formula operands
      # These correspond to the SUPPORTED_FIELD_TYPES above
      # Built from Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES where field[0] = token, field[2] = code
      LEGACY_FIELD_TYPES_HASH = Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.to_h { |field| [field[0], field[2]] }

      SUPPORTED_FIELD_TYPE_CODES = [
        LEGACY_FIELD_TYPES_HASH[:custom_text],
        LEGACY_FIELD_TYPES_HASH[:custom_decimal],
        LEGACY_FIELD_TYPES_HASH[:custom_big_number],
        LEGACY_FIELD_TYPES_HASH[:custom_checkbox],
        LEGACY_FIELD_TYPES_HASH[:custom_date_time],
        LEGACY_FIELD_TYPES_HASH[:custom_date]
      ].freeze

      # Regex to extract operands from formula expressions in liquid format
      # Matches content within double curly braces: {{operand}}
      # Same pattern as workflows_controller.rb resolve_expr_placeholders (line 433)
      OPERAND_EXTRACTION_REGEX = /{{(.*?)}}/.freeze

      # Regex to strip {{ and }} from placeholder strings when used with gsub
      # e.g. "{{cf_field1}}".gsub(STRIP_PLACEHOLDER_BRACES_REGEX, '') => "cf_field1"
      STRIP_PLACEHOLDER_BRACES_REGEX = /^{{|}}$/.freeze

      # Regex to match operands in evalserv format: #{operand}
      # Used for converting evalserv format to liquid format
      EVALSERV_FORMAT_REGEX = /#\{([^}]+)}/.freeze

      # Regex to extract slot number from formula column names
      # Matches _ri_XX suffix (e.g., formula_str_ri_01 → captures "01")
      FORMULA_COLUMN_SLOT_REGEX = /_ri_(\d+)$/.freeze
    end
  end
end
