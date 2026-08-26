# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      module TicketFinder
        include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
        include ArchivalConcern

        private

        def ticket
          @_ticket ||= ( Account.current.tickets.find_by(display_id: ticket_display_id) || fetch_archived_entity(ticket_display_id, true))
        end

        def ticket_display_id
          preserved_context['ticket_id']
        end

        def change_ticket
          @_change_ticket ||= Itil::Change.find_by(display_id: ticket_display_id)
        end
      end
    end
  end
end
