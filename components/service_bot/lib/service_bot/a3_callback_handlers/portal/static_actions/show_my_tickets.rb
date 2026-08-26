# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        class ShowMyTickets < Base
          include Concerns::TicketConcern

          private

          def tickets_found_text
            I18n.t('integrations.portal_template.tickets_show_generic', status: request_status.to_s)
          end

          def no_tickets_text
            I18n.t('integrations.portal_template.no_ticket_to_list')
          end

          def action_buttons
            [{
              id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS',
              type: 'button',
              text: I18n.t('integrations.portal_template.all_tickets'),
              data: {}
            }]
          end
        end
      end
    end
  end
end
