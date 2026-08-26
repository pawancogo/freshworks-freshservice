# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Helpers
      module FieldsConfigurationHelper
        def populate_picklist_configuration(record, picklist_values)
          return if picklist_values.blank?
          record.class.safe_send(:bulk_populate_configuration, picklist_values)
          picklist_values.each do |picklist_value|
            populate_picklist_configuration(record, picklist_value.sub_picklist_values)
          end
        end

        def verify_picklist_configurations(picklist_values)
          return if picklist_values.blank?
          verify_in_batches(picklist_values)
          picklist_values.each do |picklist_value|
            verify_picklist_configurations(picklist_value.sub_picklist_values)
          end
        end
      end
    end
  end
end
