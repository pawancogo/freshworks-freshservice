# frozen_string_literal: true
module Ticket
  module Search
    module TicketStatus
      class << self
        def update_association?(ticket_status)
          ticket_status.model_changes&.key?(:name)
        end

        def fetch_custom_write_params(ticket_status)
          {
            conditions: {
              tickets: {
                ticket_status: "helpdesk_tickets.status = #{ticket_status.status_id}"
              }
            },
            value: ticket_status.status_id
          }
        end
      end
    end
  end
end
