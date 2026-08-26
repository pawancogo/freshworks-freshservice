# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Collaboration
      class AddBotToGroupParent
        include IntegrationServices::Services::Freshconnect::Auth

        def initialize(params)
          @account = Account.current
          @tool = params[:tool]
          @realm_team_id = params[:parent_group_id]
        end

        def call
          http_call
        end

        private

        def url
          ServiceBot::Collaboration::Constants::ADD_BOT_TO_GROUP_PARENT_URL
        end

        def body
          {
            act_as: 'user',
            realm_team_id: @realm_team_id,
            realm: @tool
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
