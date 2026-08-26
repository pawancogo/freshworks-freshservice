# frozen_string_literal: true
module Contract
  class ContractItemBlueprint < ApplicationBlueprint
    view :central_skeleton do
      fields  :contract_id, :item_id, :added_on, :removed_on, :item_type
    end
  end
end
