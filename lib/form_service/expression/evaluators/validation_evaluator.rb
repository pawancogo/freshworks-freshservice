# frozen_string_literal: true

module FormService
  module Expression
    module Evaluators
      class ValidationEvaluator
        attr_reader :adapter, :attributes

        def initialize(adapter:, attributes:)
          @adapter = adapter
          @attributes = attributes
        end

        def self.call(adapter:, attributes:)
          new(adapter: adapter, attributes: attributes).call
        end

        def call
          return [] unless should_validate?

          operand_values = FormService::Expression::OperandBuilder.call(adapter: @adapter, attributes: @attributes)
          formulas, field_map = prepare_validations(operand_values)

          return [] if formulas.empty?

          Rails.logger.info("[CustomValidation] Calling ExpressionEvaluationService: formulas=#{formulas.map { |f| { expr: f[:expr], return_type: f[:return_type] } } }, operand_values=#{operand_values}")
          response = ExpressionComputer.call(
            formulas: formulas,
            operand_values: operand_values
          )

          process_validation_response(response, field_map)
        end

        private

        def should_validate?
          @adapter.validation_enabled? && @adapter.validation_fields?
        end

        # Builds formulas and field_map only for validations whose placeholder operands (e.g. {{field1}}) all have
        # present values. Validations with any empty operand are skipped.
        #
        # @param operand_values [Hash] operand name => value (e.g. from OperandBuilder)
        # @return [Array<(Array<Hash>, Hash)>] [formulas, field_map] for validations that will be run
        #
        # @example Skip when any placeholder value is empty
        #   # custom_fields: { 'field1' => 'samp', 'field2' => '', 'field3' => 'test'}
        #   # Expressions:
        #   #   1. length({{field2}}) > 5   -> SKIP (field2 empty)
        #   #   2. length({{field1}}) + length({{field2}}) > 5   -> SKIP (field2 empty)
        #   #   3. length({{field1}}) + length({{field3}}) > 5   -> RUN (both present)
        #   #   4. length({{field3}}) > 5                         -> RUN (present)
        #   prepare_validations(operand_values)  # => only formulas 3 and 4 are included
        #
        def prepare_validations(operand_values)
          formulas = []
          field_map = {}
          no_placeholder_skips = []
          operands_missing_skips = []

          @adapter.validation_fields.each do |field|
            expr = field.field_options['validation_constraint']

            operand_names_from_expr = operand_names_from_expr(expr)
            if operand_names_from_expr.empty?
              no_placeholder_skips << "field: #{field.label}, expression: #{expr.inspect}"
              next
            end

            # All operand(placeholder) values should be present. If any one of the operand(placeholder) values is empty, skip the validation.
            unless all_operands_present?(operand_names_from_expr, operand_values)
              operands_missing_skips << "field: #{field.label}, expression: #{expr.inspect}"
              next
            end

            formulas << { expr: expr, return_type: 'boolean' }
            field_map[formulas.length - 1] = field
          end

          if no_placeholder_skips.any? || operands_missing_skips.any?
            parts = []
            parts << "no placeholders(#{no_placeholder_skips.size}): #{no_placeholder_skips.join(', ')}" if no_placeholder_skips.any?
            parts << "operands missing(#{operands_missing_skips.size}): #{operands_missing_skips.join(', ')}" if operands_missing_skips.any?
            Rails.logger.info("[CustomValidation] Skipping validation for #{no_placeholder_skips.size + operands_missing_skips.size} field(s). operand_values=#{operand_values.inspect}. #{parts.join('. ')}")
          end

          [formulas, field_map]
        end

        def all_operands_present?(operand_names, operand_values)
          operand_names.all? { |name| operand_value_present?(operand_values[name]) }
        end

        def operand_names_from_expr(expr)
          expr.to_s.scan(FormService::Formula::FieldConstants::OPERAND_EXTRACTION_REGEX).flatten.map(&:strip)
        end

        def operand_value_present?(value)
          return false if value.nil?
          return false if value.is_a?(String) && value.strip.empty?

          true
        end

        def process_validation_response(response, field_map)
          return process_failure_response(response) unless response[:success]

          results = response[:results] || []
          process_success_response(results , field_map)
        end

        # log and skip entire validations if response[:success] is false
        def process_failure_response(response)
          Rails.logger.error("[CustomValidation] Skipping custom validation due to ExpressionEvaluationService failure. success=false, errors=#{response[:errors]}")
          []
        end

        def process_success_response(results, field_map)

          error_fields = []
          expression_failures = []

          idx = 0
          while idx < results.size
            result = results[idx]
            field = field_map[idx]

            # collect and skip if validation failed due to invalid expression.
            if result.key?('error')
              expression_failures << { field_id: field.id, field_label: field.label, expression: field.field_options['validation_constraint'], error: result['error'] }
            else
              unless result['result'] == true # skip if validation passed
                error_fields << field # add field to error_fields if validation failed
              end
            end
            idx += 1
          end

          if expression_failures.any?
            failure_summary = expression_failures.map { |f| "field_id=#{f[:field_id]}, field_label=#{f[:field_label]}, expression=#{f[:expression]}, error=#{f[:error]}" }.join("; ")
            Rails.logger.warn("[CustomValidation] Skipping validation for #{expression_failures.size} field(s) due to expression evaluation failure. #{failure_summary}")
          end

          error_fields
        end
      end
    end
  end
end
