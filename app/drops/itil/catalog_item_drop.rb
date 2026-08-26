class Itil::CatalogItemDrop < BaseDrop

	include Rails.application.routes.url_helpers
	include CurrencyMethods

	def initialize(source)
		super source
	end

	def name
		@source.name
	end

	def cost
		unless @source.cost != nil
			@source.cost
		else
			('%.2f'% @source.cost ) 
		end
	end

	def cost_with_currency
		cost_currency(@source.cost)
	end

	def category_name
		@source.category.name
	end

	def delivery_time
		@source.delivery_time
	end

	def created_on
		@source.created_at
	end

end
