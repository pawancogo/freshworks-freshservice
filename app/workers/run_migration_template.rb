class RunMigrationTemplate < BaseWorker
	sidekiq_options queue: :scripts

	def perform(args)
		MigrationTemplates.execute.call(args)
	end

end