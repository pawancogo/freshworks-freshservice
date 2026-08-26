# frozen_string_literal: true
module Task
  class BulkTaskActions < BaseWorker
    include Task::TaskValidationHelper

    sidekiq_options queue: :task_bulk_actions

    def perform(args)
      args = args.deep_symbolize_keys
      @task_params = args[:task_params]
      set_current_user(args)
      items = load_items_for_update(args[:task_ids], args[:action])
      items.find_each(batch_size: 30) do |task|
        begin
          @task_params.select! { |_key, val| val.present? || args[:action].eql?('restore_multiple') }
          if Task::Service::TaskParentService.closed_parent?(task) || (args[:action].eql?('update_multiple') && task_required_fields_validation(task))
            Rails.logger.info("Task update failed while performing bulk action: #{task.display_id}")
          else
            action = args[:action].eql?('delete_multiple') ? :delete : :update
            Task::TaskActionService.call(item: task, task_params: @task_params, parent_obj: task.taskable, action: action, skip_validation: true)
          end
        rescue => e
          NewRelic::Agent.notice_error(e)
        end
      end
    end

    def load_items_for_update(task_ids, action_name)
      scoper = action_name.eql?('restore_multiple') ? Itil::ItTask.unscoped.where(account_id: Account.current.id) : Account.current.itil_tasks
      scoper.excluded_tasks.exclude_archived_ws.where(display_id: task_ids).includes(:taskable)
    end
  end
end
