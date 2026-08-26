# frozen_string_literal: true
module Ticket
  module Search
    module TicketSource
      class << self
        def update_association?(ticket_source)
          ticket_source.model_changes&.key?(:value)
        end

        def fetch_custom_write_params(ticket_source)
          {
            value: ticket_source.choice_id,
            conditions: { tickets: { ticket_source: "helpdesk_tickets.source = #{ticket_source.choice_id}" } }
          }
        end
      end
    end
  end
end
