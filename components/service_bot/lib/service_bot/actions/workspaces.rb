# frozen_string_literal: true

module ServiceBot
  module Actions
    class Workspaces
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params:)
        @params = params
      end

      def call
        http_call&.body
      end

      def realm_workspace_ids
        (call.presence || {}).with_indifferent_access.dig(:data, :items) || []
      end

      private

      def http_call
        @_http_call ||= begin
          VirtualAgent::FreshconnectProxy.new(
            request_method: :get,
            url: url,
            headers: headers,
            params: query_params,
            handler_type: :freshconnect
          ).call
        rescue => e
          Rails.logger.error("Realm API request to #{url} failed: #{e.message}")
          nil
        end
      end

      def url
        @params[:user_email] ? user_realm_url : account_realm_url
      end

      def query_params
        { email: @params[:user_email] }.compact
      end

      def account_realm_url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/accounts/-/realms"
      end

      def user_realm_url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/ypages/v1/users/-/realms"
      end

      def jwt_payload
        {
          "product": 'freshservice',
          "product_account_id": Account.current.id,
          "exp": 1.hour.from_now.to_i,
          "is_server": true
        }
      end
    end
  end
end
