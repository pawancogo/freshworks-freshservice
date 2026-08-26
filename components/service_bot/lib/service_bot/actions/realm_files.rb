# frozen_string_literal: true

module ServiceBot
  module Actions
    class RealmFiles
      include IntegrationServices::Services::Freshconnect::Auth
      def initialize(params)
        @account = Account.current
        @file_id = params[:realm_file_id]
        @channel_type = params[:channel_type]
        @workspace_id = params[:realm_workspace_id]
      end

      def active_attachment_url
        (response_body || {}).with_indifferent_access.dig(:data, :item, :url).to_s
      end

      private

      def response_body
        http_call.success? ? http_call.body : nil
      end

      def http_call
        @_http_call ||= VirtualAgent::FreshconnectProxy.new(
          request_method: :get,
          url: url,
          headers: headers,
          params: query_params,
          handler_type: :freshconnect).call
      end

      def query_params
        { realm: @channel_type, realm_workspace_id: @workspace_id }
      end

      def url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/realm-files/#{@file_id}"
      end

      def jwt_payload
        {
          product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          product_account_id: @account.id,
          is_server: true,
          exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i
        }
      end
    end
  end
end
