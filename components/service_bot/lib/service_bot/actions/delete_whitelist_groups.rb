# frozen_string_literal: true

module ServiceBot
  module Actions
    class DeleteWhitelistGroups
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @group_ids = params[:group_ids]
        @realm = params[:realm]
        @workspace_id = params[:workspace_id]
      end

      def call
        http_call
      end

      private

      def http_call
        begin
          response = VirtualAgent::FreshconnectProxy.new(
            request_method: :delete,
            url: url,
            headers: headers,
            body: payload,
            handler_type: :freshconnect).call
          response
        rescue => e
          Rails.logger.info { "Exception during delete whitelist groups call #{e}" }
        end
      end

      def url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/-/whitelist"
      end

      def headers
        {
          'AUTHORIZATION' => JWT.encode(jwt_payload, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret]),
          'Content-Type' => 'application/json'
        }
      end

      def jwt_payload
        {
          'product': 'freshservice',
          'product_account_id': Account.current.id.to_s,
          'exp': 1.hour.from_now.to_i,
          'is_server': true
        }
      end

      def payload
        {
          "realm": @realm,
          "group_ids": @group_ids,
          "realm_workspace_id": @workspace_id
        }.compact
      end
    end
  end
end
