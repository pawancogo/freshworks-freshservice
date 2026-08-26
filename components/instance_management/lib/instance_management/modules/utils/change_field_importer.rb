# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class ChangeFieldImporter
        attr_reader :field_details, :custom_field, :status, :from_sync
        include InstanceManagement::Modules::Helpers::FieldsHelper

        def initialize(args)
          @status = nil
          @custom_field = args[:custom_field]
          @instance_configuration = args[:instance_configuration]
          @from_sync = args[:model_hash].delete(:from_sync)
          @field_details = args[:model_hash]
        end

        def create_custom_form_field
          shared_category_choices = extract_category_choices_params
          process_field_configuration

          custom_field = create_itil_field
          return :system_failed, custom_field unless custom_field

          process_category_choices(shared_category_choices) if custom_field.category_field?
          status ||= :completed
          return status, custom_field
        end

        private

        def module_type
          :change
        end

        def create_itil_field
          Itil::ChangeFieldService.new(field_details).create_field
        end

        def build_dependent_field(custom_field, nested_data)
          Itil::ChangeFieldService.new(nested_data, custom_field).create_dependent_field
        end

        def process_choices
          assoc = custom_field.status_field? ? ['Itil::Status', :itil_statuses_attributes] : ['Itil::PicklistValue', :picklist_values_attributes]
          picklist_data = field_details.delete(assoc[1])
          process_picklist_data(field_details, assoc, picklist_data)
        end

        def picklist_attributes(picklist_value, pk_data)
          if picklist_value.is_a?(Itil::Status)
            picklist_value.deleted? ? pk_data.slice(:name, :sla_timer, :deleted) : pk_data.slice(:name, :sla_timer)
          else
            pk_data.slice(:value)
          end
        end
      end
    end
  end
end
