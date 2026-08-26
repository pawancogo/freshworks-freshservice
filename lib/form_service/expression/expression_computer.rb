# frozen_string_literal: true

module FormService
  module Expression
    class ExpressionComputer
      def self.call(formulas:, operand_values:)
        new(formulas: formulas, operand_values: operand_values).call
      end

      def initialize(formulas:, operand_values:)
        @formulas = formulas # Array of { expr: '...', return_type: '...' }
        @operand_values = operand_values # Hash of { 'field_name' => value }
      end

      def call
        return { success: true, results: [] } if @formulas.blank?

        ExpressionEvaluationService.call(
          action: :bulk_evaluate,
          params: { formulas: @formulas, operand_values: normalize_values, cast_operand_types: false }
        )
      end

      private

      def normalize_values
        @operand_values.transform_values { |v| (v.is_a?(String) && v.blank?) ? nil : v }
      end
    end
  end
end
