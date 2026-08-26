# frozen_string_literal: true

module StatusPage
  module Templates
    class IncidentTemplatesController < TemplatesController
      before_action :load_ticket, :change_current_workspace
      before_action :validate_ticket_type, :validate_ticket_status, only: :preview

      private

      def load_ticket
        @ticket = current_account.tickets.permissible(current_user).find_by(display_id: params[:ticket_id])
        log_and_render_404 unless @ticket
      end

      def change_current_workspace
        @ticket.workspace.make_current
      end

      def validate_ticket_status
        render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.publish_closed_ticket')}, status: 400) unless @ticket.active?
        render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.publish_spam_ticket')}, status: 400) unless @ticket.visible?
      end

      def validate_ticket_type
        render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.invalid_ticket')}, status: 400) unless @ticket.status_page_ticket?
      end

      def user_or_account_context
        User.current || Account.current
      end

      def payload_data
        ticket_data = ::Ticket::TicketBlueprint.render_as_hash(@ticket, view: :private_api_show, root: :ticket)
        ticket_data.merge('timezone' => user_or_account_context&.time_zone)
      end

      def endpoint
        Constants::ENDPOINTS[:incident_templates][:member] % { id: params[:id] }
      end
    end
  end
end
