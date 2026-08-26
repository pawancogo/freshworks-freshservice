class Workers::Clockwork::RakeTaskExecutor

  @queue = "rake_task_executor"

  def self.perform(args)
    begin
      # specified in http://stackoverflow.com/a/15259172/1246368
      app = Rake.application
      app.init
      app.load_rakefile
      app[args['task']].invoke
      # use app["scheduled_task:trigger_upcoming"].reenable to invoke multiple times
      HelpdeskReports::Logger.log("Scheduler Rake in Resque: enqueued_at:#{args['enqueued_at']} executed_at:#{Time.now.utc.to_s}")
    rescue => e
      HelpdeskReports::Logger.log("Scheduler Rake failed in Resque: enqueued_at:#{args['enqueued_at']} executed_at:#{Time.now.utc.to_s} #{args.to_json}", e)
    end
  end

end
