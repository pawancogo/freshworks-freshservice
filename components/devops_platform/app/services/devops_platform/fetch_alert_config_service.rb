# frozen_string_literal: true
module DevopsPlatform
  class FetchAlertConfigService < ApplicationService
    include Constants
    attr_reader :app_name

    def initialize(args)
      @app_name = args[:app_name]
    end

    def call
      response = DevopsPlatform::ProxyService.new({}, endpoint, :GET).perform
      response_body = JSON.parse(response.body, symbolize_names: true)
      if response_body[:send_error_alert]
        user_ids = response_body.delete(:user_ids)
        response_body[:users] = fetch_users_info(user_ids) if user_ids
      end
      response_body
    end

    private

    def endpoint
      CHANNEL_URL + ENDPOINTS[:fetch_alert_config] % { app_name: app_name }
    end

    def fetch_users_info(agent_ids)
      User.where(account_id: Account.current.id, id: agent_ids, helpdesk_agent: true, deleted: false).pluck(:email)
    end
  end
end
