# frozen_string_literal: true

module FormService
  module Formula
    module ExpressionValidator
      include FieldConstants

      def valid_expression_syntax?(expression)
        return_type = get_expected_return_type
        # Use ExpressionEvaluationService for comprehensive validation
        result = ::ExpressionEvaluationService.call(
          action: :validate,
          params: {
            expr: expression,
            return_type: return_type
          }
        )

        return true if result[:success]

        @error = map_evalserv_error(result[:errors])
        false
      end

      def get_expected_return_type
        field_type = field['type'] || field[:type]
        # For custom_date_time type, check date_only flag to determine if it's date or date_time
        return ::FormService::Formula::Utils.resolve_date_output_type(field['field_options']) if field_type.to_i == Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.find { |f| f[0] == :custom_date_time }[2]
        # Build the mapping from Formserv constants
        ::Formserv::Formula::FieldMethods::FORMULA_TYPE_TO_OUTPUT[field_type.to_i]
      end

      def map_evalserv_error(errors)
        # Map external service errors to our internal error types
        error = errors&.first
        return ERROR_TYPES[:expression_evaluation_failed] unless error

        # Handle structured errors with 'code' field (from ExpressionEvaluationService)
        code = error.dig('code') || error.dig(:code)

        case code
        when 'rate_limit'
          ERROR_TYPES[:expression_rate_limit]
        when 'internal_error'
          ERROR_TYPES[:expression_evaluation_failed]
        else
          ERROR_TYPES[:expression_invalid]
        end
      end
    end
  end
end
