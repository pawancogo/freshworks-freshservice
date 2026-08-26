module Scheduler
  class TaskScheduler < Scheduler::ReminderWorker
    sidekiq_options queue: :task_scheduler, retry: 5
  end
end