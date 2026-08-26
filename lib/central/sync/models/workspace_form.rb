# frozen_string_literal: true

module Central
  module Sync
    module Models
      class WorkspaceForm < Base
        private

        # Note: We are returning total_records as 1 here because we are allowing only single Workspace form of Account.current in resync flow
        def total_records(_max_batch_limit)
          TOTAL_RECORDS
        end

        def process_records(_max_batch_limit)
          status = Central::SyncStatus.fetch(job_id)
          @central_push && push_to_central_v2(::Account.current.workspace_form)
          status&.update_progress(last_model_id: ::Account.current.workspace_form.id, records_processed: TOTAL_RECORDS)
          status&.complete
        end

        def push_to_central_v2(workspace_form)
          field_central_options = construct_central_options('workspace_field')
          choice_central_options = construct_central_options('workspace_picklist_value')
          workspace_form.flat_fields.each do |form_field|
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
