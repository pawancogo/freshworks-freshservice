# frozen_string_literal: true

module Ams
  module ChannelAuthHelper
    def auth_token
      "TOKEN #{jwt_token}"
    end

    def jwt_token(timestamp = Time.current.iso8601)
      JWT.encode({
        fs_account_id: @account.id.to_s,
        ams_account_id: Config.alert_management_config(Workspace.current.id)[:ams_account_id],
        timestamp: timestamp
      }, Config.alert_management_config(Workspace.current.id)[:secret])
    end
  end
end
