#support module for migrating task_scheduler worker from lib to app/workers. To be deleted in future deployment.
class Workers::TaskScheduler < BaseWorker
  sidekiq_options queue: :task_scheduler, retry: 5
  def perform(args)
    args[:job_id] = TaskSchedulerConfig["job_id"][args[:team]]+"#{Account.current.id}_#{args[:ticket_id]}"
    args.delete(:ticket_id)
    args.delete(:team)
    SidekiqWorker.enqueue(Scheduler::TaskScheduler, args)
  end
end