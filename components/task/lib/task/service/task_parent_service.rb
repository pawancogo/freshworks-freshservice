# frozen_string_literal: true
module Task
  module Service
    class TaskParentService
      class << self
        def closed_parent?(task)
          task.taskable.closed?
        end

        def parent_esm_privilege?(task, privilege_name)
          User.current.user_workspaces(privilege_name).map(&:display_id).include?(task.taskable.workspace_id)
        end

        def task_parent(task)
          task.taskable
        end
      end
    end
  end
end
