# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class AddUsersChannel
      include IntegrationServices::Services::Freshconnect::Auth

      def initialize(params)
        @account = Account.current
        @agent_ids = params[:agent_ids]
        @group_id = params[:group_id]
        @tool = params[:tool]
        @agent_emails = params[:agent_emails]
        @realm_workspace_id = params[:realm_workspace_id]
      end

      def call
        return [:bad_request, 400] if @agent_ids.blank? && @agent_emails.blank?
        http_call
      end

      private

      def get_emails
        agents_emails = []
        agents_emails = Account.current.agents_from_cache.each_with_object([]) { |agent, result| result << agent.email if agent.user_id.in?(@agent_ids) } if @agent_ids.present?
        @agent_emails.blank? ? agents_emails : (@agent_emails + agents_emails).uniq
      end

      def http_call
        VirtualAgent::FreshconnectProxy.new(
          request_method: :post,
          url: url,
          headers: headers,
          body: body,
          handler_type: :freshconnect).call
      end

      def url
        "#{ServiceBot::Collaboration::Constants::COLLAB_URL}/groups/#{@group_id}/users"
      end

      def body
        {
          act_as: 'user',
          realm: @tool,
          users: get_emails,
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
    end
  end
end
