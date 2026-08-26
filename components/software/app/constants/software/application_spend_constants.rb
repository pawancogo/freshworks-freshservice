# frozen_string_literal: true

module Software::ApplicationSpendConstants

	DEFAULT_FIELDS = %w(cost expense_date description)
	PARENT_RESOURCE = %w(application_id)
	
	API_FIELD_MAPPING = { cost: :amount, expense_date: :payment_date }

	# Order By
	APP_SPEND_ORDER_BY = %w(amount payment_date created_at).freeze
	DEFAULT_ORDER_BY = :created_at

	# Order Type
	DEFAULT_ORDER_TYPE = :desc

end
