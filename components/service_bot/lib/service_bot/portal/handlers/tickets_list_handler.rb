# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class TicketsListHandler < BaseIntentHandler
        private

        def content_type
          'ticket'
        end

        def items
          Array.wrap(items_payload)
        end

        def items_payload
          ::Ticket::TicketBlueprint.render_as_hash(@template_params[:tickets], view: :va_portal_ticket_card)
        end

        def action_array
          [build_base_action]
        end

        def build_base_action
          base_action = {
            id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS',
            type: 'button',
            text: I18n.t('integrations.portal_template.all_tickets'),
            data: {}
          }

          base_action
        end
      end
    end
  end
end
