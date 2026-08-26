# frozen_string_literal: true

# TODO: Cleanup this file after workspaces is live.
module Ams
  class CreateAccountService
    include Constants
    def perform
      return if current_account.alert_management_enabled?
      register
      save_config
    end

    private
    def register
      @response = ProxyService.new({ account: payload }, CHANNEL_ENDPOINTS[:ams_account], :POST).perform
    end

    def current_account
      @account ||= Account.current
    end

    def system_user
      @user ||= current_account.system_user_from_cache
    end

    def payload
      {
        PAYLOAD_KEY[:account_id] => current_account.id,
        PAYLOAD_KEY[:name] => current_account.name,
        PAYLOAD_KEY[:system_user_id] => system_user.id,
        PAYLOAD_KEY[:freshid_org_uid] => current_account.organisation&.org_uid,
        PAYLOAD_KEY[:full_domain] => current_account.full_domain
      }
    end

    def save_config
      Config.alert_management= {
        ams_account_id: parsed_response[:id],
        secret: parsed_response[:secret],
        url: parsed_response[:url],
        # To address backward compadability with workspaces
        workspace: Workspace.new(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      }
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).symbolize_keys!
    end

  end
end
