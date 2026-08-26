# frozen_string_literal: true

module Catalog
  # Shared wrapper for service catalog placeholder validation.
  module PlaceholderValidation
    private

    def validate_service_catalog_placeholders(expr:, catalog_item_id: nil, validate_field_name: nil)
      return { success: true, errors: [] } if expr.blank?

      options = {
        validation_type: 'hard',
        module_name: 'service_catalog',
        module_id: catalog_item_id
      }
      options[:validate_field_name] = validate_field_name if validate_field_name.present?

      ::ExpressionPlaceholderValidationService.call(
        expr: expr,
        options: options
      )
    end
  end
end
