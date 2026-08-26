# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      ACTION_NAME = {
        'associate' => :associate,
        'dissociate' => :dissociate,
        'reassociate' => :reassociate,
        'fetch group tickets' => :fetch_group_tickets,
        'fetch tickets' => :fetch_tickets
      }
      class GroupChannelMessageHandler
        ACTION_HANDLER = {
          associate: ServiceBot::Message::Msteams::Group::AssociateHandler,
          dissociate: ServiceBot::Message::Msteams::Group::DissociateHandler,
          reassociate: ServiceBot::Message::Msteams::Group::ReassociateHandler,
          fetch_group_tickets: ServiceBot::Message::Msteams::Group::FetchGroupTickets,
          fetch_tickets: ServiceBot::Message::Msteams::Group::FetchTickets
        }.with_indifferent_access

        def initialize(params:, query_text:)
          @params = params
          @query_text = query_text
        end

        def call
          ACTION_HANDLER[ACTION_NAME[@query_text.downcase]].new(params: @params).call
          track_metrics(@params)
        end

        private

        def track_metrics(args)
          VirtualAgent::Metrics.new(type: ACTION_NAME[@query_text.downcase], params: args, source: :ms_teams).call
        end
      end
    end
  end
end
