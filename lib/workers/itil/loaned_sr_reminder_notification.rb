#support module for migrating loaned_sr_reminder_notification worker from lib to app/workers. To be deleted in future deployment.
class Workers::Itil::LoanedSrReminderNotification < BaseWorker
  sidekiq_options queue: :task_scheduler
  def perform(args)    
    SidekiqWorker.enqueue(Scheduler::LoanedSrReminderNotification, args)      
  end
end