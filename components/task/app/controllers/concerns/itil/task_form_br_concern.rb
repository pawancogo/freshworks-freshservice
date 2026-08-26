# frozen_string_literal: true

module Itil
  module TaskFormBrConcern
    extend ActiveSupport::Concern

    # Public methods for before_action callbacks

    def validate_bulk_tasks_form_br_rules
      return if @items.blank? || @br_failed_tasks.present?

      @br_failed_tasks ||= {}
      @items.each { |task| validate_task_form_br(task) }
      remove_br_failed_tasks
    end

    private

    # Task form BR validation for bulk operations

    def validate_task_form_br(task)
      return unless task_br_supported?(task)

      result = run_task_form_validation(task, bulk_task_params)
      record_form_br_failure(task, result) unless result.success
    end

    # Validation execution methods

    def run_task_form_validation(task, task_params)
      Task::TaskFormBrValidator.new(
        task: task,
        task_params: task_params,
        private_api: private_api_request?
      ).validate
    end

    # Error handling methods

    def record_form_br_failure(task, result)
      @br_failed_tasks[task.display_id] = {} if result && result.options[:business_rule_errors].present?
    end
  end
end
