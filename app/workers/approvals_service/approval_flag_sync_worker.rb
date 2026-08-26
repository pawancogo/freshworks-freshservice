# frozen_string_literal: true

module ApprovalsService
  class ApprovalFlagSyncWorker < BaseWorker
    sidekiq_options queue: :approvals_service_sync, retry: 3

    def perform(_args)
      ApprovalsService::ErmSyncService.call
    end
  end
end
