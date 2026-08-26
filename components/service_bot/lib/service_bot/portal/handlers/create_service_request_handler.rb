# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class CreateServiceRequestHandler < BaseIntentHandler
        def content_type
          'ticket'
        end

        def items
          Array.wrap(items_payload)
        end

        def items_payload
          ::Ticket::TicketBlueprint.render_as_hash(@template_params[:ticket], view: :va_portal_ticket_card)
        end
      end
    end
  end
end
