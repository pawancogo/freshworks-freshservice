# frozen_string_literal: true

module Channel
  module Internal
    # Channel internal API: get a single catalog requested item for a ticket.
    # For use by internal services (e.g. task-service) with JWT auth.
    # GET /api/channel/internal/tickets/:ticket_id/requested_items/:id
    # PATCH /api/channel/internal/tickets/:ticket_id/requested_items/:id/update_checklist
    class RequestedItemsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern

      CHECKLIST_PERMITTED_PARAMS = %i[checklist_id checklist_status].freeze

      skip_before_action :load_object
      before_action :load_ticket
      before_action :load_requested_item

      def show
        render_view(
          ::Ticket::RequestedItemBlueprint,
          @requested_item,
          :ok,
          { view: :channel_internal, root: :requested_item, ticket_id: @ticket.display_id }
        )
      end

      def update_checklist
        if @requested_item.update(checklist_params)
          render_view(
            ::Ticket::RequestedItemBlueprint,
            @requested_item,
            200,
            { view: :base_info, root: :requested_item }
          )
        else
          render_errors(@requested_item.errors, { code: :validation_failed })
        end
      end

      private

      def load_ticket
        @ticket = Account.current.tickets.request_type_tickets.find_by(display_id: params[:ticket_id])
        head :not_found and return unless @ticket
      end

      def load_requested_item
        @requested_item = @ticket.requested_catalog_items.find_by(id: params[:id])
        head :not_found and return unless @requested_item
      end

      def checklist_params
        params.require(:checklist).permit(*CHECKLIST_PERMITTED_PARAMS)
      end
    end
  end
end
