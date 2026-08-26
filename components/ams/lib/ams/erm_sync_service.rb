# frozen_string_literal: true

module Ams
  module ErmSyncService
    extend self

    def perform
      sync_flags
    end

    private

    def sync_flags
      @response = ProxyService.new(payload, erm_sync_url, :PUT).perform
    end

    def payload
      {
        Constants::PAYLOAD_KEY[:flags] => ams_temp_flags
      }
    end

    def erm_sync_url
      Constants::CHANNEL_ENDPOINTS[:erm_sync] % { a_id: ams_account_config[:ams_account_id] }
    end

    def ams_account_config
      Ams.account_config&.config
    end

    def ams_temp_flags
      Account.current.account_additional_settings.flags.slice(*Ams.temp_flags)
    end
  end
end
