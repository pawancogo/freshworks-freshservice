# frozen_string_literal: true

module ServiceBot
  module Actions
    class PostEmoji
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(payload:)
        @account = Account.current
        @payload = payload
      end

      def call
        http_call
      end

      private

      def http_call
        # https://confluence.freshworks.com/display/COL/FS+Emoji+API
        VirtualAgent::FreshconnectProxy.new(
          request_method: :post,
          url: url,
          headers: headers,
          body: @payload[:body],
          handler_type: :freshconnect).call
      end

      def url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/#{@payload[:thread_id]}/emoji"
      end

      def jwt_payload
        {
          product: 'freshservice',
          product_account_id: @account.id,
          exp: 1.hour.from_now.to_i,
          is_server: true
        }
      end
    end
  end
end
