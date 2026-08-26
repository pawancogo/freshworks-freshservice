# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module TicketPublishableServiceValidator
      extend ::ActiveSupport::Concern

      private

      # Main validation method for publishable services
      # Only checks visibility and ticket type, allows inactive tickets
      def validate_ticket
        validate_ticket_visibility || validate_ticket_type
      end

      def validate_ticket_visibility
        return false if @ticket.visible?

        render_data(
          { code: ::I18n.t('application_errors.bad_request'), message: ::I18n.t('ticket.status_page.publishable_services_spam_ticket') },
          status: 400
        )
        true
      end

      def validate_ticket_type
        return false if @ticket.status_page_ticket?

        render_data(
          { code: ::I18n.t('application_errors.bad_request'), message: ::I18n.t('ticket.status_page.publishable_services_invalid_ticket') },
          status: 400
        )
        true
      end
    end
  end
end
