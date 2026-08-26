# frozen_string_literal: true

module FormService
  module Formula
    # Validates operands in formula expressions
    # Expects including class to have:
    #   - valid_default_operands: Array of valid default operand names
    #   - item: The form/item object with valid_formula_operand_field_names_set method
    #   - action: 'create' or 'update'
    #   - @error: Instance variable for error storage
    module OperandValidator
      include FieldConstants

      def valid_operands?(expression)
        # Extract all operands enclosed in {{}}
        operands = expression.scan(FieldConstants::OPERAND_EXTRACTION_REGEX).flatten

        operands.each do |operand|
          return unless valid_operand?(operand.strip)
        end

        true
      end

      def valid_operand?(operand)
        # Valid if it's a default operand (name, cost, etc.) OR a valid custom field
        valid_default_operands.include?(operand) || validate_custom_field_operand(operand)
      end

      def validate_custom_field_operand(operand)
        # For clone, skip validation - source item was already validated
        return true if clone_operation?

        # Custom field operands are only valid during UPDATE operations
        if action == 'create'
          @error = { type: ERROR_TYPES[:invalid_operand], params: { field_label: field_name } }
          return
        end
        valid_custom_field?(operand)
      end

      def clone_operation?
        clone_page == true
      end

      def valid_custom_field?(operand)
        return false if item.blank?

        # Check if operand exists in item's valid formula operand fields
        # This includes all field types (cf_*, multi_*, etc.)
        return true if item.valid_formula_operand_field_names_set.include?(operand)

        @error = { type: ERROR_TYPES[:invalid_operand], params: { field_label: field_name } }
        false
      end
    end
  end
end
