class Import::Freshdesk::FreshdeskTicketImport < BaseWorker
  
  sidekiq_options queue: :zendesk_ticket_import
	
  def perform(args)
    Current::MigrationQueue.enable_migration_queue!
    FsLogger.set_job_id(jid)
    RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
    Import::Freshdesk::TicketImport.new(args)
  end
  
end