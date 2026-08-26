# frozen_string_literal: true
module Itil
  module ModulesAssociationHelper
    def map_itil_records(base_item, associated_items, associated_item_type, action)
      Itil::MultiAssociationService.call(base_item: base_item, associated_items: associated_items, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[associated_item_type], action: action)
    end
  end
end
