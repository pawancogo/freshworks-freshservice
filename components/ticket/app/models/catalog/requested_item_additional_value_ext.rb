# frozen_string_literal: true
module Catalog
  class RequestedItemAdditionalValueExt < ApplicationRecord
    include Itil::SaveModelChanges

    self.table_name = 'catalog_requested_item_additional_value_exts'
    self.primary_key = :id

    belongs_to_account
    belongs_to :requested_item, class_name: 'Catalog::RequestedItem'

    # JSON attribute
    attribute :formulas, :json, default: {}

    # Get formula field value formatted for approval page display
    # Handles date formulas specially by parsing ISO 8601 strings to Date/DateTime objects
    def get_formula_field_value_for_approvals(field)
      formula_value = formulas&.dig(field.column_name)
      return if formula_value.blank?

      # Handle date formulas specially
      return get_formula_date_value(formula_value, field.field_options[:date_only]) if field.field_type == Catalog::ItemConstants::CUSTOM_DATE

      formula_value
    end

    private

    # Helper method to parse formula date values (stored as ISO 8601 strings)
    # Similar to RequestedItemValue#get_date_value but for formula fields
    def get_formula_date_value(formula_value, date_only)
      # Parse string to DateTime if needed (formula values are stored as strings)
      date_value = formula_value.is_a?(String) ? (DateTime.parse(formula_value) rescue nil) : formula_value
      # Return Date or DateTime based on date_only setting
      (date_only.to_s == 'true') ? date_value.try(:to_date) : date_value
    end
  end
end
