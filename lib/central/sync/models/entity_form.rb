# frozen_string_literal: true

module Central
  module Sync
    module Models
      class EntityForm < Base
        private

        # Note: We are returning total_records as 1 here because we are allowing only a single entity form per account in the resync flow.
        def total_records(_max_batch_limit)
          TOTAL_RECORDS
        end

        def process_records(_max_batch_limit)
          status = Central::SyncStatus.fetch(job_id)
          @central_push && push_to_central_v2(::Account.current.entity_form)
          status&.update_progress(last_model_id: ::Account.current.entity_form.id, records_processed: TOTAL_RECORDS)
          status&.complete
        end

        def push_to_central_v2(entity_form)
          field_central_options = construct_central_options('entity_field')
          choice_central_options = construct_central_options('entity_picklist_value')
          entity_form.flat_fields.each do |form_field|
            form_field.send(:push_to_central_v2, form_field.collect_properties_v2(field_central_options))
            form_field.choices.each do |choice|
              choice.send(:push_to_central_v2, choice.collect_properties_v2(choice_central_options))
            end
          end
        end

        TOTAL_RECORDS = 1
        private_constant :TOTAL_RECORDS
      end
    end
  end
end
