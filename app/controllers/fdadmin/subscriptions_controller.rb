class Fdadmin::SubscriptionsController < Fdadmin::DevopsMainController

	include Fdadmin::SubscriptionControllerMethods
	include ModelControllerMethods
  include AdminControllerMethods

	around_action :select_slave_shard, only: :account_subscription_info
	skip_before_action :check_admin_user_privilege

  def account_subscription_info
    subscription_data = ::Subscription.find_by(account_id: params[:account_id].to_i)
		render json: fetch_subscription_details(subscription_data)
	end

	def display_subscribers
		domain_details = {}
		domain_details[:filtered_accounts] = search(params[:search])
		respond_to do |format|
			format.json do
				render json: domain_details
			end
		end
	end

	def customer_summary
		customer_summary = {}
		@customer_count = cumilative_count { Subscription.customer_count }
		@free_customers = cumilative_count { Subscription.free_customers }
		@monthly_revenue = cumilative_count { Subscription.monthly_revenue }
		@free_agent_count = cumilative_count { Subscription.itil_free_agent_count }
		@customer_agent_count = cumilative_count { Subscription.paid_agent_count }
		customer_summary[:customer_count] = (@customer_count).to_i
		customer_summary[:paying_customers] = (@customer_count).to_i - (@free_customers).to_i
		customer_summary[:free_customers] = (@free_customers).to_i
		@cmrr = @monthly_revenue / (@customer_count - @free_customers) rescue 0
		customer_summary[:rpu] = @cmrr.nil? ? 0 : format_float_value(@cmrr)
		customer_summary[:cmrr] = @monthly_revenue.nil? ? 0 : format_float_value(@monthly_revenue)
		customer_summary[:paying_agents] = (@customer_agent_count).to_i
		customer_summary[:free_agent] = (@free_agent_count).to_i

		respond_to do |format|
			format.json do
				render json: customer_summary
			end
		end
	end

  def format_float_value(val)
    return val.to_s if val.is_a? Integer
    sprintf( "%0.01f", val)
  end

  def customers
  	result = {}
    fetch_customers_per_month
    fetch_signups_per_month
    fetch_signups_per_day
    converted_customers_per_month
    fetch_deleted_customers
    result[:signups_per_day] = @signups_per_day
    result[:signups_by_month] = @signups_by_month
    result[:customers_by_month] = @customers_by_month
    result[:conv_customers_by_month] = @conv_customers_by_month
    result[:deleted_total_customers] = @deleted_total_customers
    result[:deleted_paid_customers] = @deleted_paid_customers
    respond_to do |format|
			format.json do
				render json: result
			end
		end
  end

  def fetch_deleted_customers
    @deleted_paid_customers = merge_array_of_hashes(Sharding.run_on_all_replicas { DeletedCustomers.group("DATE_FORMAT(deleted_customers.created_at, '%b, %Y')").joins( " INNER JOIN subscription_payments ON deleted_customers.account_id = subscription_payments.account_id").order("deleted_customers.created_at desc").distinct.count })

    @deleted_total_customers = merge_array_of_hashes(Sharding.run_on_all_replicas { DeletedCustomers.group("DATE_FORMAT(created_at, '%b, %Y')").order(created_at: :desc).distinct.count })
  end

  def fetch_signups_per_day
    @signups_per_day = merge_array_of_hashes(Sharding.run_on_all_replicas { Account.group("DATE_FORMAT(created_at, '%d %M, %Y')").where(created_at: (30.days.ago..Time.now.end_of_day)).order(created_at: :desc).count })
  end

  def fetch_signups_per_month
    @signups_by_month = merge_array_of_hashes(Sharding.run_on_all_replicas {  Subscription.group("DATE_FORMAT(created_at, '%b, %Y')").order(created_at: :desc).where.not(created_at: :nil).count })
    @signups_by_month = @signups_by_month.sort { |k, v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i  }.reverse
  end

  def fetch_customers_per_month
    @customers_by_month = {}
    Sharding.run_on_all_replicas do
    SubscriptionPayment.group(:account_id).order(created_at: :desc).minimum(:created_at).each do |_account_id, date|
      count = @customers_by_month.fetch(date.strftime("%b, %Y"), 0)
      @customers_by_month.store(date.strftime("%b, %Y"), count + 1)
    end
    end
    @customers_by_month = @customers_by_month.sort { |k, v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i }.reverse
  end

  def converted_customers_per_month
    results = Sharding.run_on_all_replicas { Account.select(:id).group("DATE_FORMAT(accounts.created_at,'%b %Y')").joins(:subscription_payments).distinct.count }

    @conv_customers_by_month = merge_array_of_hashes(results)
    @conv_customers_by_month = @conv_customers_by_month.sort { |k, v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i }.reverse
  end
end
