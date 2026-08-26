# frozen_string_literal: true

module FormService
  module Formula
    # Computes formula fields using ExpressionEvaluationService
    # Formulas are evaluated in bulk and stored in the model's formulas JSON column
    # Failed formula computations store nil values and do not block creation
    #
    # Uses adapter pattern for module-specific logic (Catalog, Task, etc.)
    #
    # Operand Format (no prefixes):
    #   - Default fields: {{name}}, {{cost}}, {{category_name}}
    #   - Custom fields: {{cf_quantity}}, {{cf_text_1}}, etc.
    #
    # Usage:
    #   adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(item)
    #   computer = FieldComputer.new(adapter: adapter, operand_values: operand_hash)
    #   results = computer.compute_with_operands
    #
    class FieldComputer
      attr_reader :adapter, :operand_values, :retry_after_seconds

      # @param adapter [FormService::Formula::Adapters::BaseAdapter] Adapter for the source object
      # @param operand_values [Hash] Pre-built operand values for formula computation
      def initialize(adapter:, operand_values:)
        @adapter = adapter
        @operand_values = operand_values
        @rate_limited = false
        @retry_after_seconds = nil
      end

      def rate_limited?
        @rate_limited
      end

      # Computes formula fields using pre-built operand values
      # Uses @operand_values hash directly
      # @return [Hash] Hash of column_name => computed_value
      def compute_with_operands
        formula_fields = adapter.formula_fields
        return {} if formula_fields.blank?

        compute_formulas_in_bulk_with_operands(formula_fields)
      rescue => ex
        Rails.logger.error("FieldComputer compute_with_operands error: #{ex.message}")
        Rails.logger.error(ex.backtrace.join("\n"))
        {} # Return empty hash on error
      end

      private

      # Computes all formula fields using pre-built operand values
      def compute_formulas_in_bulk_with_operands(formula_fields)
        formulas = prepare_formulas_with_operands(formula_fields)
        result = call_bulk_evaluation_api(formulas)
        process_bulk_results(formulas, result)
      end

      # Prepares formulas for bulk evaluation
      # operand_values are passed separately to the evaluation service
      def prepare_formulas_with_operands(formula_fields)
        formula_fields.map do |field|
          raw_options = field.field_options
          expression = raw_options['expr'] || raw_options[:expr]
          return_type = get_formula_return_type(field, raw_options)

          {
            field: field,
            expr: expression,
            return_type: return_type
          }
        end
      end

      # Get return type for formula field, checking date_only flag for custom_date_time type
      def get_formula_return_type(field, field_options)
        # For custom_date_time type, check date_only flag to determine if it's date or date_time
        return ::FormService::Formula::Utils.resolve_date_output_type(field_options) if field.type == Formserv::Constants::DEFAULT_LEGACY_FIELD_TYPES.find { |f| f[0] == :custom_date_time }[2]

        Formserv::Formula::FieldMethods::FORMULA_TYPE_TO_OUTPUT[field.type]
      end

      def call_bulk_evaluation_api(formulas)
        normalized_operand_values = normalize_operand_values(@operand_values)
        Rails.logger.info("[FieldComputer] Calling ExpressionEvaluationService: formulas=#{formulas.map { |f| { expr: f[:expr], return_type: f[:return_type], field_label: f[:field].label } }}, operand_values=#{normalized_operand_values}")
        result = ::ExpressionEvaluationService.call(
          action: :bulk_evaluate,
          params: {
            formulas: formulas,
            operand_values: normalized_operand_values
          }
        )
        if rate_limited_response?(result)
          @rate_limited = true
          @retry_after_seconds = result[:retry_after_seconds]
        end
        result
      end

      # Normalizes operand values by converting empty strings to nil
      # This ensures that empty/missing field values are treated as nil in expression evaluation
      # Example: concat("", "some") should return nil, not "some"
      def normalize_operand_values(operand_values)
        return {} if operand_values.blank?

        operand_values.transform_values do |value|
          # Convert empty strings to nil
          # This ensures expressions with empty operands evaluate to nil instead of treating empty as valid
          (value.is_a?(String) && value.strip.empty?) ? nil : value
        end
      end

      def process_bulk_results(formulas, result)
        Rails.logger.info("[FieldComputer] ExpressionEvaluationService response: success=#{result[:success]}, results=#{result[:results]}, errors=#{result[:errors]}")

        formula_results = {}

        if result[:success] && result[:results]
          process_successful_results(formulas, result[:results], formula_results)
        else
          process_failed_results(formulas, result, formula_results)
        end

        formula_results
      end

      def process_successful_results(formulas, results, formula_results)
        index = 0
        while index < formulas.length
          formula_data = formulas[index]
          result_data = results[index]
          process_single_result(formula_data, result_data, formula_results)
          index += 1
        end
      end

      def process_single_result(formula_data, result_data, formula_results)
        field = formula_data[:field]

        if result_data && result_data.key?('result') && !result_data['result'].nil?
          computed_value = extract_computed_value_from_bulk(result_data, formula_data[:return_type])
          formula_results[field.column_name] = computed_value
        else
          error_msg = result_data&.dig('error') || 'computation returned no result'
          Rails.logger.warn("Formula field computation failed for '#{field.label}': #{error_msg}")
          formula_results[field.column_name] = nil
        end
      end

      def process_failed_results(formulas, result, formula_results)
        error_msg = result[:errors]&.first&.dig('message') || result[:error] || 'Unknown error'
        formulas.each do |formula_data|
          field = formula_data[:field]
          Rails.logger.warn("Formula field computation failed for '#{field.label}': #{error_msg}")
          formula_results[field.column_name] = nil
        end
      end

      def rate_limited_response?(result)
        return false if result.blank?

        errors = result[:errors] || result['errors']
        Array(errors).any? do |err|
          code = err.is_a?(Hash) ? (err[:code] || err['code']) : nil
          code.to_s == 'rate_limit'
        end
      end

      # Extract computed value from bulk response (result is already unwrapped from {result: value})
      def extract_computed_value_from_bulk(result_data, return_type)
        return unless result_data

        result_value = result_data['result']

        # Handle different return types
        case return_type
        when 'decimal'
          # Convert to float and round to 2 decimal places (UI supports max 2 decimal places)
          decimal_value = result_value.is_a?(String) ? result_value.to_f : result_value
          decimal_value.is_a?(Numeric) ? decimal_value.round(2) : decimal_value
        when 'boolean'
          # Convert to boolean
          !!result_value
        when 'date', 'date_time'
          # Return as string in ISO format
          result_value.is_a?(String) ? result_value : result_value.to_s
        else
          # For text type, truncate to 255 characters (same as custom_text field limit)
          result_value.is_a?(String) ? result_value[0...255] : result_value
        end
      end
    end
  end
end
