# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      module StaticActions
        class ShowSpecificTicket < Base
          include Concerns::TicketConcern

          private

          def tickets_found_text
            I18n.t('integrations.portal_template.show_specfic_ticket')
          end

          def no_tickets_text
            I18n.t('answer_bot.ticket_not_found')
          end
        end
      end
    end
  end
end
