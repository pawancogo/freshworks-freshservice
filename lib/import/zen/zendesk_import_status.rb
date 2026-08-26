class Import::Zen::ZendeskImportStatus < BaseWorker
  
  sidekiq_options queue: :zendesk_import_status
  
  def perform(args)
    FsLogger.set_job_id(jid)
    Import::Zen::ZenStatusWorker.new(args).perform
  end
   
end