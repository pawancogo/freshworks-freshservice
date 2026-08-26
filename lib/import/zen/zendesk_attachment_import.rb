class Import::Zen::ZendeskAttachmentImport < BaseWorker
  
    sidekiq_options queue: :import_attachment_worker
  
	def perform(args)
		Current::MigrationQueue.enable_migration_queue!
		FsLogger.set_job_id(jid)
		RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
		Import::Attachment.new(args).perform
	end
end