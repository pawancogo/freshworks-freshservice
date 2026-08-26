class Itil::TaskRemainderSidekiq < BaseWorker
	  sidekiq_options queue: :task_remainders

def perform(args)
    begin
      account =  Account.current
      task = account.itil_tasks.find(args[:task_id])
      return if ["Itil::Problem", "Itil::Change", "Itil::Release"].include?(task.taskable_type) && !account.features_included?(:itil_modules)
      
      Itil::Notifier.send_with_sidekiq(:task_reminder_mail, EmailNotification::TASK_REMINDER_MAIL, task)
    rescue Exception => e
      puts "something is wrong: #{e.message}"
    rescue
      puts "something went wrong"
    end
  end
end 