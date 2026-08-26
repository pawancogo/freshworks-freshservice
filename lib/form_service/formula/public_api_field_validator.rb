# frozen_string_literal: true

module FormService
  module Formula
    class PublicApiFieldValidator < FieldValidator
      # For public API, we perform all standard validations but replace
      # expression validation with expression matching.
      # Public API users cannot create or modify formula expressions -
      # they can only pass the existing expression unchanged.

      def supported_field_type?
        SUPPORTED_FIELD_TYPES.include?(field[:field_type])
      end

      private

      # Override validate_expression to use match_expression instead
      def validate_expression
        match_expression(field)
      end

      def match_expression(field)
        param_expression = field.dig('field_options', 'expr')
        return set_error(:formula_modification_not_allowed) if param_expression.blank?
        # Get existing expression from item
        existing_expression = existing_field_expression(field)
        return set_error(:formula_expression_mismatch) unless param_expression == existing_expression
        true
      end

      def existing_field_expression(field)
        return if item.blank?
        field_id = field[:id] || field['id']
        return if field_id.blank?
        original_field = item.flat_fields.find { |f| f.id.to_s == field_id.to_s }
        return if original_field.nil? || original_field.field_options.nil?
        # Convert original field expression to Liquid format for comparison
        field_hash = { 'field_options' => original_field.field_options.dup }
        convert_field_expr_to_liquid(field_hash)
        field_hash['field_options']['expr']
      end

      def set_error(type)
        @error = { type: type, params: { field_label: field_name } }
        false
      end
    end
  end
end
