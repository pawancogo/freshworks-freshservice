# frozen_string_literal: true

class Pom::PurchaseOrderApprovalBlueprint < ApplicationBlueprint
  view :approval_index do
    field :display_id, name: :id
    field :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
    field :current_level do |purchase_order|
      purchase_order.approvals.maximum(:level_id).to_i
    end
    field :levels do |purchase_order|
      Pom::Approvals.new(purchase_order, false).call
    end
  end
end
