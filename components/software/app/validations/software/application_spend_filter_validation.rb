class Software::ApplicationSpendFilterValidation < FilterValidation

	attr_accessor :cost, :description, :expense_date, :order_by, :order_type

	# validating base fields
	validates :cost, required: true, if: -> { @action == "create" }
  validates :cost, custom_numericality: { only_integer: false, greater_than: 0, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL, custom_message: :max_number_exceeded, message_options: { max_value: Cmdb::CmdbConstants::MAX_DECIMAL_VAL - 0.01 } }
	validates :description,  data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
	validates :expense_date, {date_time: { allow_nil: true }}

	#validating index fields
	validates :order_by, custom_inclusion: { in: Software::ApplicationSpendConstants::APP_SPEND_ORDER_BY }
 	validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
end
