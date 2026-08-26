# frozen_string_literal: true
module ServiceBot
  module Freddy
    class ConvSummary
      def initialize(params:)
        @params = params
        @account = Account.current
        @user = User.current
      end

      def call
        ::Freddy::AiClient.new(payload: payload, url: url).call
      end

      private

      def url
        "#{configs[:base_path]}#{configs[:conv_summary]}"
      end

      def configs
        MlServiceConfig[:freddy_advice]
      end

      def payload
        { context: channel_context }
      end

      def channel_context
        {
          account_domain: @account.full_domain,
          user_name: @user.name,
          user_id: @user.id,
          context_type: "prefilled_incident_summary",
          conversation_id: @params.dig("conversation_id"),
          internal: true
        }
      end
    end
  end
end
