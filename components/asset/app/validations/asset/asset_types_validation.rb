# frozen_string_literal: true
class Asset::AssetTypesValidation < ApiValidation
  attr_accessor :per_page, :page, :order_by, :order_type
  ASSET_TYPE_MAX_PER_PAGE = 1000
  validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
  less_than_or_equal_to: ASSET_TYPE_MAX_PER_PAGE, custom_message: :per_page_invalid,
  message_options: { max_value: ASSET_TYPE_MAX_PER_PAGE } }
  validates :order_by, custom_inclusion: { in: Asset::AssetTypeConstants::ORDER_BY_FIELDS }
  validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
end
