# frozen_string_literal: true
module ServiceBot
  module Collaboration
    module FetchNConversations
      include IntegrationServices::Services::Freshconnect::Auth

      def fetch_conversations(limit = ServiceBot::Collaboration::Constants::IMPORT_CONVERSATIONS_LIMIT)
        conversations = []
        begin
          response = ServiceBot::Collaboration::FetchConversations.new(@params).call
          return [] unless response.status.eql?(200) && response.body.present?
          response_body = @params[:tool].eql?(ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL) ? response.body.dig('data', 'items') : response.body.dig('data', 'items').reverse
          conversations.concat(response_body)
          @params[:next_cursor] = response.body.dig('data', 'next_cursor')
        end while (conversations.size < limit && @params[:next_cursor].present?)
        conversations.compact
      end
    end
  end
end
