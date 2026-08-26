# frozen_string_literal: true

module Pom
  class PurchaseOrderAssociationBlueprint < ApplicationBlueprint
    view :central_skeleton do
     fields :account_id, :purchase_order_id, :module_id, :item_id
   end
  end
end
