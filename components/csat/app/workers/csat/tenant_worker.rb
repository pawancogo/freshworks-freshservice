# frozen_string_literal: true

module Csat
  class TenantWorker < BaseWorker
    sidekiq_options queue: :survey_sync, retry: 2
    sidekiq_retry_in { |_c| Constants::TENANT_RETRY_SLEEP_TIME } # Added 1 minute sleep to avoid RPM issue during tenant creation retry

    def perform(args)
      TenantService.call(action: args[:action], account_id: args[:account_id], org_id: args[:org_id], user_id: args[:user_id])
    end
  end
end
