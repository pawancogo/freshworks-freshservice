# frozen_string_literal: true

module DocumentGenerator
  class BulkDownloadWorker < BaseWorker
    sidekiq_options queue: :document_bulk_actions, retry: 1

    def perform(args)
      Rails.logger.tagged('DOCUMENT-BULK-DOWNLOAD-WORKER', Account.current.id) do
        set_current_user(args)
        Helpdesk::Utils::LocaleMethods.set_locale
        DocumentGenerator::Services::BulkDownloadService.call(document_ids: args[:document_ids], job_id: jid)
      end
    end
  end
end
