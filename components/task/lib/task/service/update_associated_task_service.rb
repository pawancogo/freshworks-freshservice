# frozen_string_literal: true
module Task
  module Service
    class UpdateAssociatedTaskService
      class << self
        def update_parent_entity_columns(parent_obj, updated_columns)
          update_all_in_batches(parent_obj, updated_columns, TASKABLE_COLUMN_MAP)
        end

        def update_task_columns(parent_obj, updated_columns)
          update_all_in_batches(parent_obj, updated_columns, TASK_COLUMN_MAP)
        end

        private

        def update_all_in_batches(parent_obj, updated_columns, mapping_hash)
          update_params = construct_request_hsh(parent_obj, updated_columns, mapping_hash)
          query_conditions = { taskable_id: parent_obj.id, taskable_type: parent_obj.class.name }
          if Itil::ItTask.search_migration_enabled?
            # Using 'task_sync' payload_type to avoid triggering RTS update notifications
            options = { exec_method_name: :publish_to_central, args: ['task_sync'] }
            Account.current.itil_tasks.update_all_in_batches(update_params, query_conditions, options)
          else
            Account.current.itil_tasks.update_all_in_batches(update_params, query_conditions)
          end
        end

        def construct_request_hsh(parent_obj, updated_columns, mapping)
          parent_class = parent_obj.class.name
          updated_columns.each_with_object({}) do |key, hsh|
            hsh[mapping[parent_class][key]] = parent_obj.send(key)
          end
        end

        TASK_COLUMN_MAP = {
          'Helpdesk::Ticket' => { workspace_id: :workspace_id }
        }.deep_freeze

        TASKABLE_COLUMN_MAP = {
          'Helpdesk::Ticket' => { group_id: :parent_group_id, responder_id: :parent_owner_id, status: :parent_status_id, workspace_id: :parent_workspace_id },
          'Itil::Problem' => { group_id: :parent_group_id, owner_id: :parent_owner_id, status: :parent_status_id, workspace_id: :parent_workspace_id },
          'Itil::Change' => { group_id: :parent_group_id, owner_id: :parent_owner_id, status: :parent_status_id, workspace_id: :parent_workspace_id },
          'Itil::Release' => { group_id: :parent_group_id, owner_id: :parent_owner_id, status: :parent_status_id, workspace_id: :parent_workspace_id }
        }.deep_freeze

        private_constant :TASK_COLUMN_MAP, :TASKABLE_COLUMN_MAP
      end
    end
  end
end
