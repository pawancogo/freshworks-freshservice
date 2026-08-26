# frozen_string_literal: true
module Channel
  module Common
    module TcprAssociationConcern
      extend ActiveSupport::Concern
      include Channel::Internal::InternalServicesConcern
      include SanitizeSerializeValues

      def tickets
        items = load_tickets.includes(ticket_associations)
        render_view(Ticket::TicketBlueprint, items, :ok, view: view_name, root: :tickets)
      end

      # This method is intended to be overridden by including controllers to specify
      # which associations to preload for tickets.
      def ticket_associations
        []
      end

      def load_item_ids
        @item_ids = sanitize_value(params[:ids].tr(' ', '').split(',')).map(&:to_i)
      end
    end
  end
end
