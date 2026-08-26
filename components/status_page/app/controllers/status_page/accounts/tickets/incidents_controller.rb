# frozen_string_literal: true

require_relative '../disruptions_controller'

module StatusPage
  module Accounts
    module Tickets
      class IncidentsController < DisruptionsController
        include TicketLoadable

        before_action :load_ticket, :validate_ticket_not_deleted, :validate_ticket_type, :change_current_workspace

        private

        def validate_ticket_not_deleted
          log_and_render_404 if @ticket.deleted?
        end

        def validate_ticket_type
          render_data({code: I18n.t('application_errors.bad_request'), message: I18n.t('ticket.status_page.invalid_ticket_type')}, status: 400) unless @ticket.status_page_ticket?
        end

        def entity_id
          @ticket.display_id
        end

        def endpoint_key
          :account_incidents
        end

        def validate_filter_params
          super(%w(ticket_id))
        end
      end
    end
  end
end
