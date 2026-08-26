# frozen_string_literal: true
class Task::TaskNodeStatusValidator < BaseDelegator

  attr_accessor :node, :task_params, :parent_obj, :error_options, :task_obj, :options
  validate :restrict_blocked_status, if: -> { status_in_update_action? && update_to_blocked_status? && !current_status?(:blocked) && dependency_enabled? }
  validate :validate_previous_status, if: -> { status_conditions_met? }

  def initialize(node, task_params, parent_obj, task_obj, options)
    @node = node
    @task_params = Hash(task_params)
    @parent_obj = parent_obj
    @task_obj = task_obj
    @error_options = {}
    @options = options
  end

  private

  def validate_previous_status
    unless invalid_status_update?
      dependency_status_for_task_business_rule
      return
    end
    return unless task_params[:action] == :update

    handle_task_status_validation('task_sequencing_status_failure', "Status doesn't comply with the Task Sequencing Validation")
  end

  def restrict_blocked_status
    handle_task_status_validation('task_sequencing_blocked_status', 'Status cannot be set as blocked when Task Dependency is enabled')
  end

  def status_conditions_met?
    node.present? && task_params[:status].present? && dependency_enabled?
  end

  def dependency_enabled?
    parent_obj.task_dependency&.finish_to_start_dependency?
  end

  def status_in_update_action?
    task_params[:status].present? && task_params[:action] == :update
  end

  def update_to_blocked_status?
    task_params[:status] == Task::Status::BLOCKED.to_i
  end

  def current_status?(type)
    task_obj.status == Task::Status::DEFAULT_STATUSES_TYPE_WITH_ID[type]
  end

  def handle_task_status_validation(error_code, error_msg)
    if Thread.current[:"va_action_#{task_obj.id}_#{Account.current.id}"]
      task_data = node.data.detect { |tasks| tasks[:display_id] == task_obj.display_id }
      task_data.delete(:status)
      options.merge!({ update_skipped_fields: %i(status) })
    else
      errors.add(:status, error_msg, code: error_code)
    end
  end

  def dependency_status_for_task_business_rule
    RequestStore.store[:task_business_rule_dependency_status] = Task::Status::BLOCKED.to_i
  end

  def invalid_status_update?
    previous_node_present = node.prev.present?
    prev_tasks_completed = node.prev.data.all? { |task| task[:status] == Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] } if previous_node_present
    previous_node_present && !prev_tasks_completed && !update_to_blocked_status?
  end
end
