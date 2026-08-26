# frozen_string_literal: true
module Channel
  module Internal
    class RequestItemsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include Channel::Internal::RequestItemsConcern
      include ::Journeys::RequestAssociationConcern
      skip_before_action :build_object, only: [:create, :validate]
      before_action :load_object, only: [:update, :show]
      before_action :validate_sr_params, only: [:create, :update, :validate]

      # POST 'channel/internal/service_items/place_request'
      def create
        @ticket = build_ticket(params_hash(permitted_params))
        if @ticket.save_ticket!
          enqueue_service_items_associate_worker
          render_view(::Ticket::TicketBlueprint, @ticket, 201, { view: :channel_api, root: :service_request })
        else
          render_custom_errors(@ticket)
        end
      end

      def enqueue_service_items_associate_worker
        worker_args = {
          ticket_id: @ticket.id,
          items: params[:service_items],
          source_entity_id: params[:source_entity_id],
          flexible_mode: permitted_params[:flexible_mode]
        }
        SidekiqWorker.enqueue(Ticket::ServiceItemsAssociateWorker, worker_args)
      end

      def update
        @ticket = update_ticket(@ticket)
        if @ticket.save_ticket!
          delete_request_association(@ticket, params[:source_entity_id])
          render_view(::Ticket::TicketBlueprint, @ticket, 200, { view: :channel_api, root: :service_request })
        else
          render_custom_errors(@ticket)
        end
      end

      def show
        render_view(::Ticket::TicketBlueprint, @ticket, 200, { view: :channel_api, root: :service_request })
      end

      # POST 'channel/internal/service_items/validate'
      def validate
        if @sr_validation.valid?
          render_data({ valid: true }, status: :ok)
        elsif @sr_validation.error_options[:custom_field_errors].present?
          render_data({ valid: false, errors: @sr_validation.error_options[:custom_field_errors] }, status: :bad_request)
        else
          render_errors(@sr_validation.errors, @sr_validation.error_options)
        end
      end

      def load_object
        @ticket = scoper.find_by(display_id: params[:ticket_id])
        render_errors({ticket_id: 'Service Request Ticket does not exist for provided id'}, { code: :invalid_value }) unless @ticket
      end

      def permitted_params
        params.require(:request_item).permit(:subject, :agent_group_id, :workspace_id, :requester_id, :requested_for_id, :source_entity_id, :status, :flexible_mode, service_items: [:id, :quantity, custom_fields: {}])
      end

      def validate_sr_params
        @sr_validation = Validations::RequestItemsValidator.new(permitted_params, params[:action])
        return if @sr_validation.valid?
        return if params[:action] == 'validate' # Let validate action handle its own response

        render_errors(@sr_validation.errors, @sr_validation.error_options)
      end
    end
  end
end
