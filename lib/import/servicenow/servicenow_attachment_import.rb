class Import::Servicenow::ServicenowAttachmentImport < BaseWorker
	
	sidekiq_options queue: :servicenow_attachment_import

	def perform(params)
		Current::MigrationQueue.enable_migration_queue!
		FsLogger.set_job_id(jid)
		Import::Servicenow::AttachmentImport.new(params).perform
	end
end