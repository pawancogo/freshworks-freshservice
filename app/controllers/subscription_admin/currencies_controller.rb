class SubscriptionAdmin::CurrenciesController < ApplicationController
	include AdminControllerMethods

	def index
		@currencies = Subscription::Currency.all
		@currencies.each do |currency|
			instance_variable_set "@#{currency.name}_revenue", fetch_revenue(currency)
			instance_variable_set "@#{currency.name}_revenue_in_usd", usd_equivalent(currency)
		end
	end

	def update
		currency = Subscription::Currency.find_by(id: params[:id])
		currency.exchange_rate = params[:subscription_currency][:exchange_rate]
		currency.save!
		redirect_to :action => :index		
	end

	private
		def fetch_revenue(currency)			
			cumilative_count { Subscription.fetch_monthly_revenue(currency) }
		end

		def usd_equivalent(currency)
			(fetch_revenue(currency) * currency.exchange_rate).to_f
		end

		def check_admin_user_privilege
			check_user_previlege(:currency)
		end

end