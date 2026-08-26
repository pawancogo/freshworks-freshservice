# frozen_string_literal: true
module ServiceBot
  module Slack
    module Collaboration
      class CreateGroupWithUsers
        include IntegrationServices::Services::Freshconnect::Auth
        def initialize(params)
          @account = Account.current
          @realm_channel_name = params[:realm_channel_name]
          @tool = params[:tool]
          @agent_ids = params[:agent_ids]
          @agent_emails = params[:agent_emails]
          @realm_workspace_id = params[:realm_workspace_id]
        end

        def call
          return http_call unless http_call.status.eql?(201) && (@agent_ids.present? || @agent_emails.present?)
          add_users_to_channel.call
        end

        private

        def http_call
          @_response ||= VirtualAgent::FreshconnectProxy.new(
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
            realm_workspace_id: @realm_workspace_id
          }.compact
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

        def user_params
          {
            agent_ids: @agent_ids,
            tool: @tool,
            agent_emails: @agent_emails,
            group_id: group_id
          }
        end

        def group_id
          @_group_id ||= http_call.body.dig('data', 'item', 'id')
        end

        def add_users_to_channel
          @_add_users_to_channel ||= ServiceBot::Collaboration::AddUsersChannel.new(user_params)
        end
      end
    end
  end
end
