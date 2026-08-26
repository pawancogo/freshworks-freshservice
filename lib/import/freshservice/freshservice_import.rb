class Import::Freshservice::FreshserviceImport < BaseWorker	
  
  sidekiq_options queue: :zendesk_import
  
  def perform(fresh_params)
    Current::MigrationQueue.enable_migration_queue!
    FsLogger.set_job_id(jid)
    RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
    Import::Freshservice::Start.new(fresh_params).perform
  end

end