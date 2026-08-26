# frozen_string_literal: true

module ApprovalsService
  class ErmEnablementService < Erm::EnablementService
    private

    def sync_worker
      ::ApprovalsService::ErmSyncWorker
    end

    def execute_sync(_args = {})
      ApprovalsService::ErmSyncService.call
    end

    def sync_with_service?
      true
    end

    def module_name
      'APPROVALS-SERVICE'
    end
  end
end
