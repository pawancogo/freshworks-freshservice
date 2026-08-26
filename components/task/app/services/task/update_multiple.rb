# frozen_string_literal: true
module Task
  class UpdateMultiple < ApplicationService
    include Task::TaskValidationHelper

    attr_reader :params, :task_params, :failed_tasks, :unprivileged_ids

    def initialize(params, items, options = {})
      @items = Array(items)
      @params = params
      @task_params = params.except(:ids).deep_symbolize_keys
      @unprivileged_ids = options[:unprivileged_ids]
      @failed_tasks = BulkTaskFailureResponse.get_failed_items_hash(:update_multiple, { unprivileged_ids: @unprivileged_ids })
    end

    def call
      @items.each { |item| process_task_update(item) } if task_params.present?
      failed_tkt_array = failed_tasks.map { |_k, v| v[:ids] }.flatten
      valid_ids = @items.map(&:display_id) - failed_tkt_array
      enqueue_worker(valid_ids) if valid_ids.present?
      [failed_tasks, failed_tkt_array.size]
    end

    private

    def enqueue_worker(ids)
      SidekiqWorker.enqueue(
        Task::BulkTaskActions,
        task_ids: ids,
        task_params: task_params,
        action: :update_multiple
      )
    end

    def process_task_update(task)
      task_params.each { |key, value| task.send("#{key}=", value) }
      if Task::Service::TaskParentService.closed_parent?(task)
        parent_type = task.taskable_type.demodulize.downcase
        failed_tasks[:"closed_#{parent_type}"][:ids] << task.display_id
      elsif !valid_status_id?(task)
        failed_tasks[:invalid_statuses][:ids] << task.display_id
      elsif task_required_fields_validation(task)
        failed_tasks[:mandatory_field_missing][:ids] << task.display_id
      elsif task_sequencing_status_validation_failed?(task)
        failed_tasks[:task_sequencing_status_failure][:ids] << task.display_id
      elsif task_sequencing_blocked_status_validation?(task)
        failed_tasks[:task_sequencing_blocked_status][:ids] << task.display_id
      else
        ws_agent_group_validation(task)
      end
    end

    def ws_agent_group_validation(task)
      if !(valid_owner_id?(task, task_params[:owner_id]) && valid_group_id?(task, task_params[:group_id]))
        failed_tasks[:violated_workspace_items][:ids] << task.display_id
      elsif invalid_agent_group_combination?(task)
        failed_tasks[:violated_agent_groups_items][:ids] << task.display_id
      elsif task_params[:owner_id].present? && invalid_bussiness_agent?(task, task_params[:owner_id])
        failed_tasks[:violated_business_agent][:ids] << task.display_id
      end
    end
  end
end
