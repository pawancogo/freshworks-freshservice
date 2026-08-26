# frozen_string_literal: true

module DocumentGenerator
  class BulkDestroyWorker < BaseWorker
    sidekiq_options queue: :document_bulk_actions, retry: 5
    def perform(args)
      Rails.logger.tagged('DOCUMENT-BULK-DESTROY-WORKER', Account.current.id) do
        set_current_user(args)
        documents = Account.current.catalog_requested_documents.permissible(:delete_requested_document)
          .includes(:direct_attachment, :signature_requests, :signature_usage).where(id: args[:document_ids])
        documents.each do |doc|
          begin
            doc.destroy!
          rescue StandardError => e
            Result::ErrorHandler.call(e, context: "Document deletion exception: account_id=#{Account.current.id} document_id=#{doc.id}")
          end
        end
      end
    end
  end
end
