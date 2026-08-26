# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module CustomFieldHandler
        class Task < Base
          def filter_br_actions?
            !edit_privilege?
          end

          private

          def edit_privilege?
            return false unless task_entity

            ::Task::Services::PrivilegeValidator.edit_privilege?(
              module_type: module_type,
              entity: task_entity
            )
          end

          def task_entity
            @task_entity ||= load_task
          end

          def load_task
            ::Task::Services::PublicInterface.new.load_entity(
              entity_id: module_id,
              entity_type: module_type
            )
          end
        end
      end
    end
  end
end
