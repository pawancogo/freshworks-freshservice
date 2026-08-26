# frozen_string_literal: true

module ServiceBot
  module Actions
    class WhitelistedGroups
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @account = Account.current
        @channel_type = params[:channel_type]
        @workspace_id = params[:workspace_id]
      end

      def call
        @_call ||= http_call
      end

      def groups
        ServicebotBlueprint.render_as_hash(whitelisted_items, view: :slack_groups).map { |hash| hash.slice("id", "channel_id", "channel_name") }
      end

      def group_ids
        groups.map { |group| group['id'] }
      end

      private

      def response_body
        call.body if call.success?
      end

      def whitelisted_items
        (response_body || {}).with_indifferent_access.dig(:data, :items) || []
      end

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :get,
          url: url,
          headers: headers,
          params: query_params,
          handler_type: :freshconnect).call
      end

      def query_params
        { realm: @channel_type, realm_workspace_id: @workspace_id }.compact
      end

      def url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups/-/whitelist"
      end

      def jwt_payload
        {
          product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          product_account_id: @account.id,
          exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          is_server: true
        }
      end
    end
  end
end
