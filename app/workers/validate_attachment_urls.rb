class ValidateAttachmentUrls < BaseWorker
  
  sidekiq_options queue: :import_validator

  def perform(params)
    Import::ValidateWorker.new(params).perform
  end
end
