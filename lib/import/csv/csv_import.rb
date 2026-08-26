class Import::Csv::CsvImport < BaseWorker 
 
  sidekiq_options queue: :zendesk_import
  
  def perform(csv_params)
    FsLogger.set_job_id(jid)
    RequestStore.write(:import_id, Admin::DataImport.admin_imports.first&.id)
    Import::Csv::Start.new(csv_params).perform
  end
end