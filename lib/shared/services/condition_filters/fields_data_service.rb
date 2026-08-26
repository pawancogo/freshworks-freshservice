# frozen_string_literal: true
module Shared
  module Services
    module ConditionFilters
      class FieldsDataService
        attr_reader :field, :module_name

        # field - Instance of ConditionFilters::Presenters
        def initialize(field:, module_name:)
          @field = field
          @module_name = module_name
        end

        def field_info
          field_data = basic_field_data
          field_data[:choices] = field.field_choices
          field_data[:cust_choices] = field.customised_choices if field.try(:customise_choices?)
          field_data = field.nested_field_info(field_data) if field.try(:nested_field?)
          field_data
        end

        private

        def basic_field_data
          field_data = {}
          field_data[:name] = field.name
          field_data[:label] = field.label
          field_data[:field_type] = field.field_type
          field_data[:dom_type] = field.dom_type
          field_data[:ignore_action] = field.name if ignore_action?(field)
          field_data[:ignore_condition] = field.name if ignore_condition?(field)
          field_data[:column_name] = field.column_name if field.try(:column_name)
          field_data[:module_name] = module_name
          field_data
        end

        def ignore_action?(field)
          Shared::Services::ConditionFilters::FieldsData::Constants::IGNORE_ACTION_FIELDS.include?(field.name) || field.try(:ignore_action?)
        end

        def ignore_condition?(field)
          field.try(:ignore_condition?)
        end
      end
    end
  end
end
