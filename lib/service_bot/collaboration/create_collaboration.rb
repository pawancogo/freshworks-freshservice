# frozen_string_literal: true

module ServiceBot
  module Collaboration
    module CreateCollaboration
      include IntegrationServices::Services::Freshconnect::Auth
      include ServiceBot::Collaboration::Utils

      def initialize(params)
        @account = Account.current
        @context = params[:context]
        @context_id = params[:context_id]
        @tool = params[:tool]
      end

      def call
        create_collab_if_required
        http_call
      end

      private

      def http_call
        # https://confluence.freshworks.com/pages/viewpage.action?spaceKey=COL&title=MS+Teams+Freshservice+Contextual+Collab+API+Contracts
        VirtualAgent::FreshconnectProxy.new(
          request_method: :post,
          url: url,
          headers: headers,
          body: payload,
          handler_type: :freshconnect).call
      end

      def url
        ServiceBot::Collaboration::Constants::CREATE_COLLABORATION_URL
      end

      def jwt_payload
        {
          product: ServiceBot::Collaboration::Constants::FRESHSERVICE,
          product_account_id: @account.id,
          context_id: @context_id,
          context_type: @context.singularize,
          user_email: User.current.email,
          exp: ServiceBot::Collaboration::Constants::EXPIRY_LIMIT.hour.from_now.to_i,
          is_server: true
        }
      end

      def create_collab_if_required
        return if context_item.collabs.find_by(group_id: @group_id).present?
        collab_entry = Itil::Collab.new(context: context_item, user: User.current, channel: @tool, account_id: @account.id, group_id: @group_id)
        collab_entry.save
      end
    end
  end
end
