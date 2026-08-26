# frozen_string_literal: true
module Task
  class TaskActionService < ApplicationService
    include Task::TaskServiceHelper
    attr_accessor :item, :task_params, :parent_obj, :action, :options, :skip_validation, :processor_obj

    TASK_ACTION_HANDLER = {
      create: Task::TaskCreateService,
      update: Task::TaskUpdateService,
      delete: Task::TaskDeleteService
    }

    def initialize(item: nil, task_params: {}, parent_obj:, action: nil, options: {}, skip_validation: false)
      @item = item
      @task_params = task_params.merge(action: action)
      @parent_obj = parent_obj
      @action = action
      @options = options
      @options[:total_tasks] = @parent_obj.itil_tasks.count
      @skip_validation = skip_validation
    end

    def call
      @processor_obj = Task::TaskProcessorService.new(item: item, parent_obj: parent_obj, action: action, task_params: task_params, options: options)
      @processor_obj.call
      return @processor_obj.result unless @processor_obj.result.success
      update_impacted_tasks(@processor_obj.impacted_tasks)
    end

    private

    def update_impacted_tasks(impacted_tasks)
      return Task::TaskResponse.new(true, @item) if impacted_tasks.blank?
      task_with_action = result = Task::TaskResponse.new(false, @item)
      ActiveRecord::Base.transaction do
        begin
          impacted_tasks.each do |task|
            if task.key?(:action)
              task_with_action = result = TASK_ACTION_HANDLER[task[:action]].call(item: item, task_params: set_task_params(task, impacted_tasks).except(:action), skip_validation: skip_validation, parent_obj: parent_obj, options: options)
            else
              result = TASK_ACTION_HANDLER[:update].call(item: processor_obj.tasks_by_id[task[:id]], task_params: set_task_params(task, impacted_tasks), parent_obj: parent_obj, skip_validation: true, options: options)
            end
            raise_task_validation_error(result)
          end
        rescue => err
          log_task_errors(err, impacted_tasks, result)
        end
      end
      set_item_from_result(task_with_action, result)
    end

    def log_task_errors(err, impacted_tasks, result)
      if err.is_a?(Task::TaskValidationError)
        Rails.logger.error("Task validation failed - error - #{result.item&.errors.inspect}")
      else
        Rails.logger.error("Error occurred while updating impacted tasks - #{err.inspect} - #{err.backtrace[0..10]}")
        NewRelic::Agent.notice_error(err, {task_action_service: true, arguments: impacted_tasks})
      end
      raise ActiveRecord::Rollback
    end

    def raise_task_validation_error(result)
      raise Task::TaskValidationError.new('Task Validation Failed') if result.error_options_present
    end

    def set_item_from_result(task_with_action, result)
      result.item = task_with_action.item if task_with_action.present? && task_with_action.success && result.success
      result
    end

    def set_task_params(task, impacted_tasks)
      if task.key?(:action)
        (impacted_tasks.size == 1) ? task.merge(is_dependent_task: false, has_dependent_tasks: false) : task.merge(is_dependent_task: false, has_dependent_tasks: true)
      else
        task.merge(is_dependent_task: true, has_dependent_tasks: false)
      end
    end
  end
end
