# frozen_string_literal: true
module Task
  class TaskOlaUpdate < BaseWorker
    sidekiq_options queue: :task_ola_update

    BATCH_SIZE = 300

    def perform(args)
      @current_account = Account.current
      @taskable_type = args[:taskable_type]
      @updated_statuses = args[:updated_statuses]
      update_tasks_ola
    end

    private

    def update_tasks_ola
      task_statuses = status_choices(@taskable_type)

      @updated_statuses.each do |status_id|
        status = task_statuses.find { |status| status.id == status_id }
        status.ola_timer_enabled? ? update_task_due_by(status_id) : update_ola_timer(status_id)
      end
    end

    def update_task_due_by(status_id)
      tasks = tasks_with_matching_status(status_id)
      tasks.find_each(batch_size: BATCH_SIZE) do |task|
        begin
          task.update_resolution_time_by_bhrs
          if task.ola_policy_id.present? && !task.manual_ola
            task.update_dueby
            task.update_columns(due_date: task.due_date) if task.due_date_changed?
            send_reminder_notification(task) if task.notify_before != 0 # enqueue reminder notifications for updated task due date
          end
          task.task_state.ola_timer_stopped_at = nil
          task.task_state.save
        rescue => e
          NewRelic::Agent.notice_error(e)
        end
      end
    end

    def update_ola_timer(status_id)
      tasks = tasks_with_matching_status(status_id)
      tasks.find_each(batch_size: BATCH_SIZE) do |task|
        begin
          task.update_resolution_time_by_bhrs
          task.task_state.ola_timer_stopped_at ||= Time.zone.now
          task.task_state.save
          remove_reminder_notification(task.id) if !task.manual_ola # remove reminder notifications for tasks, if ola timer is off for a status.
        rescue => e
          NewRelic::Agent.notice_error(e)
        end
      end
    end

    def status_choices(taskable_type)
      @current_account.safe_send("#{taskable_type.demodulize.downcase}_task_form").active_fields.detect { |fld| fld.name == 'status' && !fld.custom }.choices
    end

    def tasks_with_matching_status(status_id)
      @current_account.itil_tasks.includes(:task_state).where(taskable_type: @taskable_type, status: status_id)
    end

    def remove_reminder_notification(task_id)
      reminder_args = { method: 'deque_job', id: task_id, partition: KairosWrapper::LOW_RPM, webhook_params: { to_invoke: 'task_remainders' } }
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, reminder_args)
    end

    def send_reminder_notification(task)
      reminder_args = { method: 'enque_job', id: task.id, scheduled_time: task.due_date.ago(task.notify_before).iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: @current_account.id, to_invoke: 'task_remainders'}}
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, reminder_args)
    end
  end
end
