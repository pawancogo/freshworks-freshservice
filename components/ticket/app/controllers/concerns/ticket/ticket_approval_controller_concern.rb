# frozen_string_literal: true

module Ticket
  module TicketApprovalControllerConcern
    extend ActiveSupport::Concern
    def fetch_parent_object
      fetch_parent_ticket || fetch_archived_entity(params[:ticket_id])
    end

    def fetch_parent_ticket
      current_account.tickets.request_type_tickets.find_by(display_id: params[:ticket_id])
    end

    def can_access_parent?
      verify_ticket_permission(api_current_user, @item, false)
    end
  end
end
