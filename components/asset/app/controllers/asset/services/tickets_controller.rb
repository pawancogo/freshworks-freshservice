# frozen_string_literal: true

module Asset
  module Services
    class TicketsController < Ticket::TicketsController
      skip_before_action :load_ticket_filter, :load_object, only: :index
      before_action :load_parent, only: :index
      around_replica_for(actions: %i[index])

      def index
        render_private_api_index
      end

      private

      def load_parent
        @service = current_account.config_items.services.find_by(display_id: params[:id])
        log_and_render_404 unless @service
      end

      def fetch_tickets
        @service.service_impacted_tickets
      end

      def render_private_api_index
        result = fetch_data_for_table_ui
        if count_only?
          render_data({ count: result })
        else
          meta = { offset: @pagy.offset, has_next: @pagy.next.present? }
          render_view(blue_print, @items, :ok, view: :service_association, root: :tickets, include: params[:include], meta: meta)
        end
      end

      def additional_permitted_fields
        [:query_hash, :only, :cache]
      end

      def filter_type
        'Cmdb::Filters::Service::TicketFilter'
      end
    end
  end
end
