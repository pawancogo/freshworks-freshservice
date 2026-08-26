# frozen_string_literal: true
module Cmdb
  class ProductFilterValidation < ApiValidation
	attr_accessor :name, :ci_type_id, :item_type, :manufacturer, :status, :acq_mode, :depreciation_id, :description, :q, :page, :per_page, :exclude_vendor

	validates :name, required: true, if: -> { @action == "create" }
	validates :name, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :ci_type_id, required: true, if: -> { @action == "create" }
	validates :ci_type_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }, unless: -> { @action == 'list' }
	validates :manufacturer, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
	validates :exclude_vendor, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, if: -> { @action == 'list' }
	validates :item_type, custom_inclusion: { in: Cmdb::ProductConstants::ITEM_TYPE.values }, if: -> { @action == 'list' }
	validates :status, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Itil::Product::STATUS_NAMES_BY_KEY.invert }
	validates :acq_mode, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Itil::Product::MODE_NAMES_BY_KEY.invert }
	validates :depreciation_id, custom_numericality: { allow_nil: true, only_integer: true, greater_than: 0 }
	validates :description, data_type: { rules: String, allow_nil: true }
	validates :q, required: true, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, if: -> { @action == "search" }
	validates :page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
	validates :per_page, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param,
																							less_than_or_equal_to: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page], custom_message: :per_page_invalid,
																							message_options: { max_value: ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page] } }
  end
end
