module Software::ApplicationSpendsTestHelper

	def create_app_spend(args={})
		expense = FactoryBot.build(:cmdb_expense)
		expense.cost = args[:amount] if args[:amount]
		expense.description = args[:description] if args[:description]
		expense.expense_date = args[:payment_date] if args[:payment_date]
		expense.item_type = Cmdb::Expense::ITEM_TYPES[:cmdb_application]
		app = args[:application] || create_application
		expense.item_id = app.id
		expense.save!
		expense
	end

	def app_spends_index_pattern(app_spends_array)
		app_spends = []
		app_spends_array.each do |spend|
			app_spends << app_spend_pattern(spend)["spend"]
		end
		{
			"spends" => app_spends
		}
	end

	def app_spend_pattern(spend)
		{
			"spend" => {
				"id" => spend.id,
				"created_at" => format_date_for_api(spend.created_at),
				"updated_at" => format_date_for_api(spend.updated_at),
				"amount" => spend.cost.to_f,
				"description" => spend.description,
				"payment_date" => format_date_for_api(spend.expense_date)
			}
		}
	end

end
