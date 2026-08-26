# frozen_string_literal: true
module Task
  module TaskDueDateConcern
    extend ActiveSupport::Concern

    included do
      after_commit :update_tasks_ola_on_status_update, on: :update
    end

    def update_tasks_ola_on_status_update
      updated_statuses = []
      status_field = flat_fields.detect { |field| field if field.name == 'status' && !field.custom }
      prev_statuses = field_choices[status_field.id]
      return unless prev_statuses

      status_field.choices.each do |status|
        old_choice = prev_statuses[status.id]
        next unless old_choice
        updated_statuses << status.id if status_ola_timer_changed?(status, old_choice)
      end

      return if updated_statuses.blank?
      enqueue_ola_update_job(updated_statuses)
    end

    private

    def taskable_type
      FormService::Constants::IT_TASK_MODULE_WITH_TASKABLE_TYPE_HASH[module_id]
    end

    def status_ola_timer_changed?(status, old_choice)
      old_choice[:ola_timer].to_s != status.choice_options[:ola_timer]
    end

    def enqueue_ola_update_job(updated_statuses)
      SidekiqWorker.enqueue(Task::TaskOlaUpdate, {
        account_id: Account.current.id,
        taskable_type: taskable_type,
        updated_statuses: updated_statuses
      })
    end
  end
end
