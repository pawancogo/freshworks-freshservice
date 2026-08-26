class Import::Servicenow::ServicenowImport < BaseWorker
	
	sidekiq_options queue: :servicenow_import
	
	def perform(servicenowparams)
		Current::MigrationQueue.enable_migration_queue!
		FsLogger.set_job_id(jid)
		Import::Servicenow::Start.new(servicenowparams).perform
	end
	
end



