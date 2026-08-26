# frozen_string_literal: true

module DocumentGenerator
  class StorageDataDestroyer < BaseWorker
    sidekiq_options queue: :document_generator, retry: 1
    attr_accessor :storage_provider_app_id

    def perform(args = {})
      begin
        @storage_provider_app_id = args[:storage_provider_app_id]
        update_document_templates
        cleanup_requested_documents_storage_data
      rescue => e
        Rails.logger.error("Error in STORAGE_DATA_DESTROYER for account_id:#{Account.current.id}")
        Result::ErrorHandler.call(e, context: 'STORAGE_DATA_DESTROYER')
      end
    end

    private

    def update_document_templates
      DocumentTemplate.where(storage_app_id: storage_provider_app_id).find_each(batch_size: 200) do |template|
        template.update(storage_app_id: nil, storage_config: nil)
      end
    end

    def cleanup_requested_documents_storage_data
      Account.current.catalog_requested_documents
        .where(storage_app_id: storage_provider_app_id)
        .find_each(batch_size: 200) do |requested_document|

          update_params = {
            storage_app_id: nil,
            storage_status: nil
          }

          update_params[:meta] = requested_document.meta.except('storage_meta') if requested_document.meta.present? && requested_document.meta['storage_meta'].present?

          requested_document.update(update_params)
        end
    end
  end
end
