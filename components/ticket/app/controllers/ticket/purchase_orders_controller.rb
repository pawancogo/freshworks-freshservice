# frozen_string_literal: true

module Ticket
  class PurchaseOrdersController < Ticket::ApplicationController
    include Ticket::AssociationCommonMethods
    include DefaultLocaleConcern

    before_action :load_ticket, only: [:index]
    before_action :verify_permission, only: [:index]

    def index
      super
      render_view(Pom::PurchaseOrderBlueprint, @items, 200, view: :api_association, root: :purchase_orders, meta: { has_next: response.headers['Link'].present? })
    end

    private

    def load_objects
      @items = @ticket.purchase_orders.exclude_archived_ws.order(created_at: :asc)
      super(@items)
    end

    def validate_filter_params
      super(Ticket::ItilCommonConstants::TICKET_ID)
    end

    def feature_name
      :purchase_order
    end
  end
end
