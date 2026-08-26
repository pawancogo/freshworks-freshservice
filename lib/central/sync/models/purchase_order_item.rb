# frozen_string_literal: true

module Central::Sync::Models
  class PurchaseOrderItem < Base
    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'purchase_order_items',
        updated_at: 'purchase_order_items'
      },
      in: {
        id: 'purchase_order_items'
      }
    }.deep_freeze

    private

    def association
      :purchase_order_items
    end
  end
end
