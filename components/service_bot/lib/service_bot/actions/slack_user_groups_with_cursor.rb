# frozen_string_literal: true

module ServiceBot
  module Actions
    class SlackUserGroupsWithCursor
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @account = Account.current
        default_params = {
          types: 'PRIVATE,PUBLIC',
          realm: 'slack',
          act_as: 'user',
          limit: ServiceBot::Collaboration::Constants::SLACK_GET_CHANNELS_MAX_LIMIT
        }
        @params = default_params.merge(params).slice(:realm, :types, :act_as, :cursor, :limit)
      end

      def call
        channels_size = 0
        list_of_channels = []
        begin
          response = http_call
          is_success = response.status.eql?(200)
          break unless is_success
          channels_size = channels_size + response.body.dig('data', 'items').size
          list_of_channels.concat(response.body.dig('data', 'items'))
          @params.merge!({cursor: response.body.dig('data', 'next_cursor')})
        end while response.body.dig('data', 'next_cursor').present? && channels_size < ServiceBot::Collaboration::Constants::SLACK_CHANNELS_LIMIT
        response.body['data']['items'] = list_of_channels if is_success
        response
      end

      private

      def http_call
        # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=COL&title=API+Documentation#APIDocumentation-GetGroup/Channel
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
          "product": ServiceBot::Collaboration::Constants::FRESHSERVICE,
          "product_account_id": @account.id,
          "exp": ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          "is_server": true,
          "user_email": User.current.email
        }
      end
    end
  end
end
