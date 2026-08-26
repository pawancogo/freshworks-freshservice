# frozen_string_literal: true

module IntegrationServices
  module Services
    module A3
      # Invokes Agent Studio (A3) advice API for portal, Slack, MS Teams, and other channels.
      class Advice
        include Ams::AgentStudioJwtConcern

        def initialize(payload:)
          @payload = payload
          @account = Account.current
          @current_user = User.current
        end

        def call
          http_call
        end

        private

        def http_call
          Rails.logger.info "A3::Advice request: url=#{url}, payload=#{@payload}"
          VirtualAgent::A3Proxy.new(
            request_method: :put,
            url: url,
            headers: headers,
            body: @payload,
            handler_type: :a3
          ).call
        end

        def url
          "#{configs[:host]}#{configs[:advice_path]}"
        end

        def headers
          {
            'Authorization' => "Bearer #{generate_jwt_token}",
            'Content-Type' => 'application/json',
            'x-request-id' => Thread.current[:message_uuid],
            'account-id' => @account.id.to_s
          }
        end

        def configs
          SERVICE_BOT_CONFIG[:ai_agent_studio]
        end
      end
    end
  end
end
