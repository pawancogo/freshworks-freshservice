# frozen_string_literal: true

module Central::Sync::Models
  class PurchaseOrder < Base
    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'purchase_orders',
        updated_at: 'purchase_orders'
      },
      in: {
        id: 'purchase_orders'
      }
    }.deep_freeze

    private

    def association
      :purchase_orders
    end
  end
end
