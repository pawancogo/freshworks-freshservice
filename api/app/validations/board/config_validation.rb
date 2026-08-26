# frozen_string_literal: true
class Board::ConfigValidation < ApiValidation
  attr_accessor :column_id, :card_order, :last_loaded_entity

  validates :column_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }
  validates :last_loaded_entity, custom_numericality: { only_integer: true, greater_than: 0 }, if: :private_api?
  validates :card_order, required: true, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } },
    custom_length: { maximum: Board::Constants::CARD_ORDER_MAX_LIMIT, message: :array_too_long, element_type: 'IDs' }
end
