# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Helpers
      module ItilFieldPopulationConfigurationHelper
        include InstanceManagement::Modules::Helpers::FieldsConfigurationHelper

        def populate_all_configuration
          super
          scoper.find_each(batch_size: 300) do |record|
            record.class.safe_send(:bulk_populate_configuration, record.nested_fields)
            record.class.safe_send(:bulk_populate_configuration, record.itil_statuses)
            populate_picklist_configuration(record, record.picklist_values)
          end
        end

        def verify_all_configurations
          scoper.find_each(batch_size: 300) do |record|
            validate_configuration(record)
            verify_in_batches(record.nested_fields)
            verify_in_batches(record.itil_statuses)
            verify_picklist_configurations(record.picklist_values)
          end
          instance_config_ids_tracker
        end
      end
    end
  end
end
