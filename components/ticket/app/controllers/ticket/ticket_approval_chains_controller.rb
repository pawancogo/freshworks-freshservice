# frozen_string_literal: true

module Ticket
  class TicketApprovalChainsController < ::Itil::ApiApprovalChainsController
    include Ticket::TicketConcern
    include ArchivalConcern
    include Ticket::TicketApprovalControllerConcern

    private

    def validate_filter_params
      super(%w(ticket_id))
    end
  end
end
