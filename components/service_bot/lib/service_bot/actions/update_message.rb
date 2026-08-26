# frozen_string_literal: true

module ServiceBot
  module Actions
    class UpdateMessage
      include IntegrationServices::Services::Freshconnect::Auth
      def initialize(payload:, send_as: nil)
        @payload = payload
        @send_as = send_as
      end

      def call
        http_call
      end

      private

      def http_call
        # https://confluence.freshworks.com/display/COL/API+Documentation#APIDocumentation-Updateexternalmessage
        VirtualAgent::FreshconnectProxy.new(
          request_method: :put,
          url: url,
          headers: headers,
          body: @payload,
          handler_type: :freshconnect).call
        rescue StandardError => e
          Rails.logger.error("Freshconnect API call failed: #{e.class} - #{e.message}")
      end

      def url
        # Single path segment for Freshconnect.
        # Slack stream ids are simple message TS strings; GChat now sends a dot-joined
        # +<space_id>.<msg_id>+ via +ext_ch_msg_id+ (per Freshchannel fix). +ERB::Util.url_encode+
        # is safe for both — dots are unreserved and pass through, slashes (if any) get encoded.
        encoded = ERB::Util.url_encode(@payload[:stream_id].to_s)
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/ext-messages/#{encoded}"
      end

      def jwt_payload
        payload = {
          product: 'freshservice',
          product_account_id: Account.current.id,
          exp: 1.hour.from_now.to_i,
          is_server: true
        }
        payload[:user_email] = @send_as if @send_as
        payload
      end
    end
  end
end
