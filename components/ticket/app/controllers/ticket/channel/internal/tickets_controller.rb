# frozen_string_literal: true

module Ticket
  module Channel
    module Internal
      class TicketsController < Ticket::TicketsController
        include ::Channel::Internal::InternalServicesConcern
        skip_before_action  :after_load_object, only: :show

        # Channel internal API: validate ticket privileges for a user.
        # For use by internal services (e.g. task-service) with JWT auth.
        # GET /api/channel/internal/tickets/:id/check_privileges
        #
        # Response format:
        # {
        #   allowed: true/false,           # Whether user has access to the ticket
        #   code: 'ticket_trashed',       # Optional: Error code when allowed is false
        #                                  # Possible values:
        #                                  #   - 'ticket_trashed': Ticket has been trashed/deleted
        #                                  #   - 'access_denied': User doesn't have permission (when allowed is false and no specific code)
        # }
        def check_accessible
          # Check if ticket is trashed
          return render_response_data(allowed: false, code: 'ticket_trashed') if !@item.archive_ticket? && @item.schema_less_ticket.try(:trashed)

          # Validate ticket permission
          has_permission = User.current.has_ticket_permission?(@item)
          render_response_data(
            allowed: has_permission,
            code: has_permission ? nil : 'access_denied'
          )
        rescue => e
          Rails.logger.error("Error validating ticket privilege: #{e.message}")
        end

        private

        def render_response(_options)
          render_view(blue_print, @item, :ok, blueprinter_options)
        end

        def blueprinter_options
          super.merge!(
            view: :private_api_show,
            root: :ticket
          )
        end

        def render_response_data(data)
          @response_data = data
          render '/response', status: :ok
        end
      end
    end
  end
end
