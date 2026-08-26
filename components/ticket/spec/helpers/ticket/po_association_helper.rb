# frozen_string_literal: true

module Ticket
  module PoAssociationHelper
    PAGE = 1
    CUSTOM_PER_PAGE = 1

    def response_pattern(purchase_orders)
      {
        purchase_orders: build_body(purchase_orders),
        meta: build_meta(purchase_orders)
      }
    end

    def build_body(purchase_orders)
      purchase_orders.map do |model|
        hsh = {
          'id': model.display_id,
          'name': model.name,
          'po_number': model.po_number,
          'status': Pom::PurchaseOrder.status_ids[model.status_id],
          'status_name': I18n.t("search.purchase_order.statuses.#{model.status_id}"),
          'workspace_id': model.workspace_id
        }
        hsh
      end
    end

    def build_meta(purchase_orders)
      purchase_orders = purchase_orders.paginate(page: PAGE, per_page: CUSTOM_PER_PAGE)
      {
        has_next: purchase_orders.total_pages > purchase_orders.current_page
      }
    end
  end
end
