# frozen_string_literal: true
module Task
  module TaskValidationHelper
    def valid_owner_id?(task, owner_id)
      return validate_owner_id_in_client_acl?(task, owner_id) if Account.current.msp_client_acl?
      owner_id.present? ? task.workspace.agents_from_cache.any? { |agent|  agent.user_id == owner_id } : true
    end

    def valid_group_id?(task, group_id)
      group_id.present? ? task.workspace.groups_from_cache.any? { |group|  group.id == group_id } : true
    end

    def valid_status_id?(task)
      taskable_mod = task.taskable_type.demodulize.downcase
      Task::Status.fetch_active_status_ids(taskable_mod).include?(task.status)
    end

    def invalid_agent_group_combination?(task)
      return false if task.group_id.nil? || task.owner_id.nil?
      task.workspace.agent_groups.participant.where(group_id: task.group_id, user_id: task.owner_id).blank?
    end

    def invalid_bussiness_agent?(task, owner_id)
      task.workspace.agents_from_cache.detect { |agent|  agent.user_id == owner_id }.business_agent? && !task.taskable_type.eql?(Task::FilterConstants.parent_mapping_key_by_model[:ticket])
    end

    def task_mandatory_fields(task)
      task.custom_form.all_fields_from_cache.select { |field| field.required_for_create || (task.completed? && field.required_for_closure) }
    end

    def task_required_fields_validation(task)
      task_fields = task_mandatory_fields(task)
      task_fields.each do |field|
        return true if task.safe_send(field.name).blank?
      end
      false
    end

    def task_sequencing_status_validation_failed?(task)
      return if no_dependency?(task) || task.stack_rank == 1 || !task.changes.key?(:status)
      parent_obj = task.taskable
      previous_tasks = parent_obj.itil_tasks.where(stack_rank: task.stack_rank - 1)
      previous_tasks_completed = previous_tasks.all? { |task| task.status == Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] }
      !previous_tasks_completed && !blocked_status?(task)
    end

    def task_sequencing_blocked_status_validation?(task)
      return if no_dependency?(task) || !task.changes.key?(:status)
      blocked_status?(task)
    end

    private

    def no_dependency?(task)
      task.taskable.task_dependency.blank? || task.taskable.task_dependency.no_dependency?
    end

    def blocked_status?(task)
      task.status == Task::Status::BLOCKED.to_i
    end

    def validate_owner_id_in_client_acl?(task, owner_id)
      owner_id.present? ? WorkspaceStrategies::Helpers::User.fetch(:workspace_access, Account.current.users.find_by(id: owner_id), task.workspace_id) : true
    end
  end
end
