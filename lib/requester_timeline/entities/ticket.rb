# frozen_string_literal: true

module RequesterTimeline
  module Entities
    class Ticket < Base
      def batch_fetch(ids)
        Helpdesk::Ticket
          .where(display_id: ids, account_id: Account.current.id)
          .includes(:requester, :responder, :ticket_status)
          .index_by(&:display_id)
      end

      def accessible?(agent, ticket)
        agent.privilege?(:manage_tickets, ticket, options: { workspace_id: ticket.workspace_id })
      end

      def display_event_type = 'ticket_create'

      def build_event_data(raw_event, ticket, agent)
        has_access = accessible?(agent, ticket)
        build_ticket_hash(ticket, has_access)
      end

      def build_deleted_event_data(raw_event)
        {
          display_id: raw_event.dig(:content, :properties, :display_id),
          human_display_id: raw_event.dig(:content, :properties, :human_display_id),
          has_access: false,
          deleted: true
        }.compact
      end

      private

      def build_ticket_hash(ticket, has_access)
        hash = ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :requester_timeline)
        hash[:has_access] = has_access
        hash
      end
    end
  end
end
