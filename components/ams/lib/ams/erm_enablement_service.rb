# frozen_string_literal: true

module Ams
  class ErmEnablementService < Erm::EnablementService
    private

    def sync_worker
      Ams::ErmSyncWorker
    end

    def execute_sync(_args = {})
      Ams::ErmSyncService.perform
    end

    def sync_with_service?
      Ams.account_config&.config.present?
    end

    def module_name
      'AMS'
    end
  end
end
