# frozen_string_literal: true
module ServiceBot
  module Collaboration
    class ViewConversations
      include IntegrationServices::Services::Freshconnect::Auth
      include ServiceBot::Collaboration::Utils

      def initialize(params)
        @account = Account.current
        @params = params
      end

      def call
        response = fetch_conversations_handler.call
        return response unless response.status.eql?(200)
        response_items = response.body.with_indifferent_access.dig(:data, :items)
        conversation_items = (@params[:tool].eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) && response_items.present?) ? response_items.reverse : response_items
        response.body['data']['items'] = transform_messages(conversation_items) if conversation_items
        response
      end

      private

      def fetch_conversations_handler
        ServiceBot::Collaboration::FetchConversations.new(@params)
      end
    end
  end
end
