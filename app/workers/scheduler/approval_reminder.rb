module Scheduler
  class ApprovalReminder < Scheduler::ReminderWorker
    sidekiq_options queue: :approval_reminder, retry: 5
  end
end