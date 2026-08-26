# frozen_string_literal: true
module Itil
  class AssociationValidation < ::ApiValidation
    attr_reader :item_ids

    validates :item_ids, required: true, data_type: { rules: Array , allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, custom_length: { maximum: -> { ::Itil::ApiItilConstants::ITIL_BULK_ACTION_LIMIT }, message_options: { element_type: :values } }, on: :associate
  end
end
