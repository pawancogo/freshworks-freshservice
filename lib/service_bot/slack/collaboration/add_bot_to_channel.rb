# frozen_string_literal: true

module ServiceBot
  module Slack
    module Collaboration
      class AddBotToChannel
        include IntegrationServices::Services::Freshconnect::Auth

        def initialize(params)
          @account = Account.current
          @tool = params[:tool]
          @realm_channel_id = params[:parent_group_id]
          @workspace_id = params[:workspace_id]
        end

        def call
          http_call
        end

        def id
          call.body.dig('data', 'item', 'id')
        end

        private

        def url
          ServiceBot::Collaboration::Constants::CREATE_GROUP_URL
        end

        def body
          {
            act_as: 'user',
            realm_channel_id: @realm_channel_id,
            realm: @tool,
            realm_workspace_id: @workspace_id
          }
        end

        def http_call
          VirtualAgent::FreshconnectProxy.new(
            request_method: :post,
            url: url,
            headers: headers,
            body: body,
            handler_type: :freshconnect).call
        end

        def jwt_payload
          {
            product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
            product_account_id: @account.id,
            exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
            is_server: true,
            user_email: User.current.email
          }
        end
      end
    end
  end
end
