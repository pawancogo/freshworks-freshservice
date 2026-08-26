# frozen_string_literal: true

module ServiceBot
  module Actions
    class BaseCollabGroups
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params: {})
        @account = Account.current
        @params = build_params(params)
      end

      def call
        response = http_call
        response.success? ? response.body.dig('data', 'items') : []
      end

      def channel_name_for(group_id)
        return '' if group_id.blank?

        groups = call
        groups&.find { |g| g['id'].to_s == group_id.to_s }&.dig('realm_channel_name') || ''
      rescue StandardError => e
        Rails.logger.error "Error :: Fetching channel data from Freshconnect services: #{e}"
        ''
      end

      private

      def build_params(params)
        base_params = default_params.merge(params).with_indifferent_access.slice(:realm, :types, :act_as, :cursor, :limit)
        base_params[:act_as] = act_as
        base_params[:realm_workspace_id] = params[:workspace_id] if params[:workspace_id].present?
        base_params
      end

      def default_params
        {
          types: 'PRIVATE,PUBLIC',
          realm: realm,
          act_as: 'bot',
          limit: 200
        }
      end

      def realm
        raise NotImplementedError, "#{self.class} must implement #realm"
      end

      def act_as
        'bot'
      end

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :get,
          url: url,
          headers: headers,
          body: @payload,
          handler_type: :freshconnect,
          params: @params
        ).call
      end

      def url
        "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/collab/v1/groups"
      end

      def jwt_payload
        {
          "product": 'freshservice',
          "product_account_id": @account.id,
          "exp": 1.hour.from_now.to_i,
          "is_server": true,
          "user_email": User.current&.email
        }
      end
    end
  end
end
