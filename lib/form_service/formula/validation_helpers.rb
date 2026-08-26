# frozen_string_literal: true

module FormService
  module Formula
    module ValidationHelpers
      include FieldConstants

      def supported_field_type?
        SUPPORTED_FIELD_TYPE_CODES.include?(field['type'].to_i)
      end

      def field_type_changed?
        # For update action, check if the field type has changed from the original
        return unless action == 'update' && item.present?

        field_id = field['id']
        return if field_id.blank?

        # Find the original field in the item using memoized cache
        original_field = item.flat_fields_by_id[field_id]
        return unless original_field

        # Compare field types
        new_type = field['type'] || (ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field[:field_type].to_sym])
        original_field.type != new_type
      end

      def placeholder_empty?
        placeholder = field['placeholder']
        placeholder.nil? || placeholder.to_s.strip.empty?
      end

      def field_is_required?
        # Check if the field is marked as required (mandatory) - it's a top-level field attribute
        required_value = field['required'] || field[:required]
        required_value == true || required_value == 'true'
      end

      def formula_field?
        true_value?(field.dig('field_options', 'formula'))
      end

      private

      def true_value?(value)
        value == 'true' || value == true
      end
    end
  end
end
