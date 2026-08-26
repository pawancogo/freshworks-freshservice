# frozen_string_literal: true

module FormService
  module Formula
    class FieldValidator
      include FieldConstants
      include OperandValidator
      include ExpressionValidator
      include ValidationHelpers
      include FormService::Formula::ExpressionHelper

      attr_reader :field, :action, :formula_referenced_field_names, :item, :error, :valid_default_operands, :clone_page

      # @param field [Hash] Field definition hash
      # @param action [String] 'create' or 'update'
      # @param referenced_field_names [Set] Set of field names referenced by other formulas
      # @param item [Object] The form/item object (e.g., Catalog::Item, Task)
      # @param valid_default_operands [Array] List of valid default operand names (e.g., ['name', 'cost'])
      # @param clone_page [Boolean] Whether this is a clone operation (skips operand validation)
      def initialize(field, action, referenced_field_names = Set.new, item = nil, valid_default_operands = [], clone_page = false)
        @field = field.with_indifferent_access
        @action = action.to_s
        @formula_referenced_field_names = referenced_field_names
        @item = item
        @valid_default_operands = valid_default_operands
        @clone_page = clone_page
        @error = nil
      end

      def valid?
        # Only validate if this is actually a formula field
        return true unless formula_field?

        validate_field_type_support &&
          validate_type_immutability &&
          validate_placeholder &&
          validate_required_field &&
          validate_expression
      end

      def field_name
        field['label'] || field[:label]
      end

      private

      def validate_field_type_support
        return true if supported_field_type?

        @error = :invalid_field_type
        false
      end

      def validate_type_immutability
        return true unless action == 'update' && field_type_changed?

        @error = { type: ERROR_TYPES[:type_immutable], params: { field_label: field_name } }
        false
      end

      def validate_placeholder
        return true if placeholder_empty?

        @error = { type: ERROR_TYPES[:placeholder_not_empty], params: { field_label: field_name } }
        false
      end

      def validate_required_field
        return true unless field_is_required?

        @error = { type: ERROR_TYPES[:cannot_be_mandatory], params: { field_name: field_name } }
        false
      end

      def validate_expression
        valid_expression?
      end

      def valid_expression?
        expression = field.dig('field_options', 'expr')
        return if expression.blank? && (@error = { type: ERROR_TYPES[:expression_blank], params: { field_label: field_name } })

        # Short-circuit evaluation preserves error context from each validator
        valid_operands?(expression) && valid_expression_syntax?(expression)
      end
    end
  end
end
