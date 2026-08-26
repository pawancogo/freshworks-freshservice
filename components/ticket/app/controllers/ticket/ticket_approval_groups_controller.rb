# frozen_string_literal: true

module Ticket
  class TicketApprovalGroupsController < Itil::ApiApprovalGroupsController
    include Ticket::TicketConcern
    include ArchivalConcern
    include Ticket::TicketApprovalControllerConcern

    private

    def validate_filter_params
      super(%w(ticket_id))
    end

    def notification_type
      EmailNotification::SERVICE_REQUEST_APPROVAL
    end
  end
end
