# frozen_string_literal: true

module StatusPage
  class ErmSyncService < ::ApplicationService
    def call
      return unless status_page_account_config
      sync_flags
    end

    private

    def sync_flags
      ProxyService.new(payload, erm_sync_url, :PUT).perform
    end

    def payload
      {
        flags: status_page_temp_flags
      }
    end

    def erm_sync_url
      Constants::ENDPOINTS[:erm_sync] % { account_id: status_page_account_config[:account_id] }
    end

    def status_page_account_config
      StatusPage.account_config&.config
    end

    def status_page_temp_flags
      current_account.flags.slice(*StatusPage.temp_flags)
    end
  end
end
