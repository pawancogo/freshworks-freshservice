# frozen_string_literal: true
class Workflow::Scheduled::TaskExecutor < Workflow::Scheduled::BaseExecutor
  sidekiq_options queue: :scheduled_workflow_task, retry: 0

  private

  def evaluate_on_list(current_workspace, workflow, offset = 0, limit = MAX_LIMIT)
    tasks_list(current_workspace, workflow, offset, limit).distinct
  end

  def feature_enabled?(workflow)
    parent_type_id = workflow.additional_config[:task_parent_id]
    return Account.current.features_included?(:itil_modules) if parent_type_id != Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]
    true
  end

  def data_changed?(rec)
    return true if super(rec)
    return rec.task_state&.changed? || rec.flexifield_0&.changed? || rec.flexifield_1&.changed? || rec.taskable&.changed?
  end

  def tasks_list(current_workspace, workflow, offset, limit)
    parent_type_id = workflow.additional_config[:task_parent_id]
    scoper(current_workspace, :itil_tasks).non_completed_tasks.where(taskable_type: TASKABLE_TYPES[parent_type_id]).where(created_at: 6.months.ago..Time.now.utc).order(created_at: :desc, id: :desc).offset(offset).limit(limit)
  end

  def table_name(module_id)
    'itil_tasks'
  end
end
