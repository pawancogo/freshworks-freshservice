# frozen_string_literal: true

module IntegrationServices
  module Services
    module A3
      class ContextSwitch
        include Ams::AgentStudioJwtConcern
        # This api will update A3 channel product ticket id to the context switch tenant ticket id (dm thread id)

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
          VirtualAgent::A3Proxy.new(
            request_method: :patch,
            url: url,
            headers: headers,
            body: @payload,
            handler_type: :a3
          ).call
        rescue StandardError => e
          Rails.logger.error "A3::ContextSwitch failed: account_id=#{@account.id} url=#{url} error=#{e.class}: #{e.message}"
          nil
        end

        def url
          "#{configs[:host]}/ai-apps/api/v1/tickets/context-switch"
        end

        def configs
          SERVICE_BOT_CONFIG[:ai_agent_studio]
        end
      end
    end
  end
end
