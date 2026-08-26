# frozen_string_literal: true

module Analytics
  class PlatformToken
    def call
      http_call.body
    end

    def self.auth
      Analytics::PlatformToken.new.call.dig('response', 'authToken')
    end

    private

    def http_call
      VirtualAgent::FreshconnectProxy.new(
        request_method: :post,
        url: url,
        headers: {},
        body: payload,
        handler_type: :analytics
      ).call
    end

    def url
      "#{FRESHVISUALS_CONFIG['base_url']}/login"
    end

    def payload
      {
        appName: WorkspaceStrategies::Helpers::Analytics.fetch('client_name'),
        auth: ::Freddy::Analytics.ai_platform_analytics_token
      }
    end
  end
end
