# frozen_string_literal: true

module StatusPage
  class ErmEnablementService < Erm::EnablementService
    private

    def sync_worker
      ::StatusPage::ErmSyncWorker
    end

    def execute_sync(_args = {})
      StatusPage::ErmSyncService.call
    end

    def sync_with_service?
      StatusPage.account_config&.config.present?
    end

    def module_name
      'STATUS-PAGE'
    end
  end
end
