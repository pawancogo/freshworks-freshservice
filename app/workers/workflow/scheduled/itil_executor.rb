# frozen_string_literal: true
class Workflow::Scheduled::ItilExecutor < Workflow::Scheduled::BaseExecutor
  sidekiq_options queue: :scheduled_workflow_itil, retry: 0

  def feature_enabled?(workflow)
    Account.current.features_included?(:itil_modules)
  end

  def data_changed?(rec)
    return true if super(rec)
    return rec.custom_field&.changed? || rec.additional_data&.changed? || rec.change_body&.changed? || rec.change_state&.changed? || rec.multi_select_values&.changed? || rec.notes&.any? { |a|a&.changed? } || rec.itil_tasks&.any? { |a|a&.changed? } if rec.is_a? Itil::Change
    return rec.custom_field&.changed? || rec.additional_data&.changed? || rec.problem_body&.changed? || rec.problem_state&.changed? || rec.notes&.any? { |a|a&.changed? } || rec.itil_tasks&.any? { |a|a&.changed? } if rec.is_a? Itil::Problem
    return rec.custom_field&.changed? || rec.additional_data&.changed? || rec.release_body&.changed? || rec.release_state&.changed? || rec.notes&.any? { |a|a&.changed? } || rec.itil_tasks&.any? { |a|a&.changed? } if rec.is_a? Itil::Release
  end

  # @overload evaluate_on_list()
  def evaluate_on_list(current_workspace, workflow, offset = 0, limit = MAX_LIMIT)
    case workflow.module_id
    when Workflow::WF_MODULES_LIST['problem']
      scoper(current_workspace, :problems).unresolved.where(deleted: false).where(created_at: 6.months.ago..Time.now.utc).order(created_at: :desc, id: :desc).offset(offset).limit(limit).distinct
    when Workflow::WF_MODULES_LIST['change']
      scoper(current_workspace, :itil_changes).unresolved.where(deleted: false).where(created_at: 6.months.ago..Time.now.utc).order(created_at: :desc, id: :desc).offset(offset).limit(limit).distinct
    when Workflow::WF_MODULES_LIST['release']
      scoper(current_workspace, :releases).unresolved.where(deleted: false).where(created_at: 6.months.ago..Time.now.utc).order(created_at: :desc, id: :desc).offset(offset).limit(limit).distinct
    end
  end

  def table_name(module_id)
    case module_id
    when Workflow::WF_MODULES_LIST['problem']
      'itil_problems'
    when Workflow::WF_MODULES_LIST['change']
      'itil_changes'
    when Workflow::WF_MODULES_LIST['release']
      'itil_releases'
    end
  end
end
