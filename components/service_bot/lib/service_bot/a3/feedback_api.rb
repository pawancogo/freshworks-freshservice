# frozen_string_literal: true

module ServiceBot
  module A3
    class FeedbackApi
      include Ams::AgentStudioJwtConcern

      AI_AGENT_STUDIO_HOST = SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :host)
      AI_AGENT_STUDIO_FEEDBACK_URI = SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :feedback_uri)

      def initialize(payload:)
        @payload = payload
        @account = Account.current
        @current_user = User.current
      end

      def call
        post_feedback
      rescue StandardError => e
        Rails.logger.error("A3 Feedback API failed for account_id: #{@account.id}, error: #{e.message}")
        raise
      end

      private

      def post_feedback
        VirtualAgent::A3Proxy.new(
          request_method: :post,
          url: url,
          body: @payload,
          headers: headers,
          handler_type: :a3
        ).call
      end

      def url
        "#{AI_AGENT_STUDIO_HOST}#{AI_AGENT_STUDIO_FEEDBACK_URI}"
      end
    end
  end
end
