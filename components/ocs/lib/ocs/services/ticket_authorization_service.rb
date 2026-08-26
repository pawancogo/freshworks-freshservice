# frozen_string_literal: true
module Ocs
  module Services
    class TicketAuthorizationService < ApplicationService
      attr_reader :user, :ticket_display_id

      def initialize(ticket_display_id: nil)
        @ticket_display_id = ticket_display_id
      end

      # Determines the access level for tickets based on the presence of a specific ticket display ID.
      # If a specific ticket display ID is provided, it checks if the user has access to that particular ticket.
      def call
        return [] if ticket_display_id.blank?

        fetch_single_ticket_access(ticket_display_id)
      end

      private

      def fetch_single_ticket_access(ticket_display_id)
        ticket = Account.current.tickets.find_by(display_id: ticket_display_id)
        return [] unless ticket

        access_to_ticket?(ticket) ? [ticket_display_id] : []
      end

      def access_to_ticket?(ticket)
        User.current.privilege?(:notify_oncall_responders, ticket, options: { workspace_id: ticket.workspace_id })
      end
    end
  end
end
