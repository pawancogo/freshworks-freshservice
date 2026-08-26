# frozen_string_literal: true

module Workload::HandleEntityDeleteToggleHelper
  private

  def restore_itil_task_workload_data
    SidekiqWorker.enqueue(Workload::RestoreItilTasksWorkloadWorker, resource_calendar_args)
  end

  def handle_entity_soft_delete
    it_tasks = itil_tasks
    return if it_tasks.blank?
    return destroy_itil_task_workload_data if deleted
    restore_itil_task_workload_data
  end

  def destroy_itil_task_workload_data
    SidekiqWorker.enqueue(Workload::DestroyItilTasksWorkloadWorker, resource_calendar_args)
  end
end
