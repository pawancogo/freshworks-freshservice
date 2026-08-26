# frozen_string_literal: true

module ExpressionEvaluationConstants
  # Keys permitted under +options+ for validate/evaluate (nested strong params).
  ALLOWED_VALIDATE_OPTIONS = [
    :module_name, :module_id, :validation_type, :validate_field_name, :validation_context,
    { field_details: [:name, :type, { options: {} }] }
  ].freeze

  # Allowed parameters for validate endpoint
  ALLOWED_VALIDATE_PARAMS = [:expr, :return_type, { options: ALLOWED_VALIDATE_OPTIONS }].freeze

  # Allowed parameters for evaluate endpoint (includes validate params + operand_values)
  ALLOWED_EVALUATE_PARAMS = (ALLOWED_VALIDATE_PARAMS + [:suppress_errors, { operand_values: {} }]).freeze

  # Allowed parameters for bulk_evaluate endpoint
  # formulas: array of {expr: string, return_type: string}
  # operand_values: hash (optional, shared across all formulas)
  # suppress_errors: boolean string (optional, suppresses error details in response)
  ALLOWED_BULK_EVALUATE_PARAMS = [:suppress_errors, { formulas: [:expr, :return_type] }, { operand_values: {} }].freeze
end
