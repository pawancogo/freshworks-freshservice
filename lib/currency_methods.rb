module CurrencyMethods

	def select_currency
		@currency_symbol = current_account.currency_symbol
	end
    
    def cost_currency cost
    	"#{Account.current.currency_symbol} #{"%.2f" % cost.to_f}"
    end

end
