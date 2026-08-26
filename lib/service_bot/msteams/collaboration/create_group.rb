# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Collaboration
      class CreateGroup
        include IntegrationServices::Services::Freshconnect::Auth

        def initialize(params)
          @account = Account.current
          @realm_channel_name = params[:realm_channel_name]
          @description = params[:description]
          @realm_team_id = params[:realm_team_id]
          @group_parent_id = params[:group_parent_id]
          @tool = params[:tool]
        end

        def call
          http_call
        end

        private

        def http_call
          VirtualAgent::FreshconnectProxy.new(
            request_method: :post,
            url: url,
            headers: headers,
            body: body,
            handler_type: :freshconnect).call
        end

        def url
          ServiceBot::Collaboration::Constants::CREATE_GROUP_URL
        end

        def body
          {
            realm_channel_name: @realm_channel_name,
            realm: @tool,
            act_as: 'user',
            description: @description,
            realm_team_id: @realm_team_id,
            group_parent_id: @group_parent_id,
            type: 'PUBLIC'
          }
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
