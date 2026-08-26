# frozen_string_literal: true

module Ams
  module Util

    def ams_token
      data = { ams_account_id: ams_account_id, fs_account_id: Account.current.id, timestamp: Time.zone.now.iso8601 }
      # data = { timestamp: Time.zone.now.iso8601 }
      JWT.encode(data, secret)
    end

    def ams_account_id
      ems_config[:ams_account_id]
    end

    def header
      {
        'Content-Type' => 'application/json',
        'Authorization' => "TOKEN #{ams_token}",
        'account-id' => ams_account_id,
        'X-Request-Id' => Thread.current[:message_uuid]
      }
    end

    private
    def ems_config
      @config ||= Ams.account_config.config
    end

    def secret
      ems_config[:secret]
    end
  end
end