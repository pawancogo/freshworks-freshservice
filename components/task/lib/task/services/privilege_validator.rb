# frozen_string_literal: true
module Task
  module Services
    class PrivilegeValidator
      PRIVILEGE_MAP = {
        problem_task:  :manage_problem_tasks,
        change_task:   :manage_change_tasks,
        ticket_task:   :manage_ticket_tasks
      }.freeze

      TASKABLE_PRIVILEGES = {
        ticket: :manage_tickets,
        change: :view_changes,
        problem: :view_problems
      }.freeze

      class << self
        def view_privilege?(module_type:, entity:, user: ::User.current)
          taskable_privilege?(entity) || assigned_to_user_or_user_group?(entity, user)
        end

        def edit_privilege?(module_type:, entity:, user: ::User.current)
          manage_task_privilege?(module_type, entity) || assigned_to_user_or_user_group?(entity, user)
        end

        private

        def taskable_privilege?(task)
          Users::Acl::PublicInterface.privilege?(
            privilege: TASKABLE_PRIVILEGES[taskable_type(task)],
            entity: task.taskable
          )
        end

        def manage_task_privilege?(module_type, task)
          Users::Acl::PublicInterface.privilege?(
            privilege: PRIVILEGE_MAP[module_type.to_sym],
            entity: task.taskable
          )
        end

        def assigned_to_user_or_user_group?(task, user)
          owned_by_user?(task, user) || belongs_to_user_group?(task, user)
        end

        def owned_by_user?(task, user)
          task.owner_id == user.id
        end

        def belongs_to_user_group?(task, user)
          user_agent_group_ids(user).include?(task.group_id)
        end

        def user_agent_group_ids(user)
          user.agent_groups.pluck(:group_id)
        end

        def taskable_type(task)
          task.taskable_type.demodulize.downcase.to_sym
        end
      end
    end
  end
end
