# frozen_string_literal: true
module Central
  module Sync
    module Models
      class EmployeeOffboardingForm < Central::Sync::Models::Base
        def total_records(max_batch_limit)
          1
        end

        def process_records(max_batch_limit)
          status = Central::SyncStatus.fetch(job_id)
          @central_push && push_to_central(::Account.current.employee_offboarding_form)
          status&.update_progress(last_model_id: ::Account.current.employee_offboarding_form.id, records_processed: 1)
          status&.complete
        end

        def push_to_central(employee_offboarding_form)
          field_central_options = construct_central_options('employee_offboarding_field')
          employee_offboarding_form.flat_fields.each do |form_field|
            form_field.send(:push_to_central_v2, form_field.collect_properties_v2(field_central_options))
          end
        end
      end
    end
  end
end
