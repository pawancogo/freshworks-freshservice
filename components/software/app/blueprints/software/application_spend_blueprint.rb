# frozen_string_literal: true

class Software::ApplicationSpendBlueprint < ApplicationBlueprint

	view :skeleton do 
		field :amount do |expense|
			expense.cost.to_f
		end
		field :description
		field :expense_date, name: :payment_date
	end

end
