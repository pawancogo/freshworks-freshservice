class SubscriptionAdmin::SubscriptionsController < ApplicationController
  
  include ModelControllerMethods
  include AdminControllerMethods 
  
  before_action :set_selected_tab, only: [ :customers ]
  skip_before_action :check_admin_user_privilege , only: [ :index ]

  
  def index
    access_restricted = false
    if !current_user  
      flash[:notice] = "You dont have access to view this page"
      access_restricted = true
      routing_url = is_partner_session? ? partner_import_partner_login_url : admin_subscription_login_url
    elsif is_partner_user?  
      flash[:notice] = "You dont have access to view this page"
      access_restricted = true
      routing_url = partner_import_imports_url
    end
    redirect_to(routing_url)  if access_restricted   
    if current_user && current_user.has_role?(:accounts)
      @customer_count = cumilative_count { Subscription.customer_count }
      @free_customers = cumilative_count { Subscription.free_customers }
      @monthly_revenue = cumilative_count { Subscription.monthly_revenue }
      @cmrr = @monthly_revenue/(@customer_count - @free_customers) rescue 0
      @customer_agent_count = cumilative_count { Subscription.paid_agent_count }
      @subscriptions = search(params[:search])
      @day_passes = cumilative_count { SubscriptionPayment.day_pass_purchases }
      @free_agent_count = cumilative_count { Subscription.itil_free_agent_count } + cumilative_count { Subscription.free_agent_count }
    end
    
  end  
  
  def deleted_customers
    @deleted_customers = DeletedCustomers.where('status not in ?',[0]).order(created_at: :desc) 
                                              #:order => "created_at DESC")
    @deleted_customers = @deleted_customers.paginate( :page => params[:page], :per_page => 30)
  end

  def fetch_deleted_customers
     @deleted_paid_customers = merge_array_of_hashes(Sharding.run_on_all_replicas { DeletedCustomers.group("DATE_FORMAT(deleted_customers.created_at, '%b, %Y')").joins( " INNER JOIN subscription_payments ON deleted_customers.account_id = subscription_payments.account_id").order('deleted_customers.created_at' => 'desc').distinct.count })

    @deleted_total_customers = merge_array_of_hashes(Sharding.run_on_all_replicas { DeletedCustomers.group("DATE_FORMAT(created_at, '%b, %Y')").order(created_at: :desc).distinct.count })

  end
  
  def customers
    fetch_customers_per_month
    fetch_signups_per_month
    fetch_signups_per_day
    converted_customers_per_month
    fetch_deleted_customers
  end
   
   def fetch_signups_per_day
     @signups_per_day = merge_array_of_hashes(
      Sharding.run_on_all_replicas do
        Account.group("DATE_FORMAT(created_at, '%d %M, %Y')").
          where(created_at: (30.days.ago..Time.now.end_of_day)).order(created_at: :desc).count
      end
    )
   end
   
   def fetch_signups_per_month
     @signups_by_month = merge_array_of_hashes(Sharding.run_on_all_replicas {  Subscription.group("DATE_FORMAT(created_at, '%b, %Y')").order(created_at: :desc).where.not(created_at: :nil).count })
     @signups_by_month = @signups_by_month.sort { |k,v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i  }.reverse
   end
  
  def fetch_customers_per_month
    @customers_by_month = {}
    Sharding.run_on_all_replicas do
    SubscriptionPayment.group(:account_id).order(created_at: :desc).minimum(:created_at).each do |account_id,date|
      count = @customers_by_month.fetch(date.strftime("%b, %Y"),0)
      @customers_by_month.store(date.strftime("%b, %Y"),count+1)
    end
    end
   @customers_by_month =  @customers_by_month.sort { |k,v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i }.reverse
 end
   
   def converted_customers_per_month
    
    results = Sharding.run_on_all_replicas { Account.select(:id).group("DATE_FORMAT(accounts.created_at,'%b %Y')").joins(:subscription_payments).distinct.count }

    @conv_customers_by_month = merge_array_of_hashes(results)
    @conv_customers_by_month =  @conv_customers_by_month.sort { |k,v| Time.parse(k[0]).to_i <=> Time.parse(v[0]).to_i }.reverse
  end
  
  #"name","full_domain","name","email","created_at","next_renewal_at","amount","agent_limit","subscription_plan_id","renewal_period","subscription_discount_id"
  def customers_csv
   
    csv_string = CSVBridge.generate do |csv| 
      # header row 
      csv << ["name","full_domain","contact name","email","created_at","next_renewal_at","amount","agent_limit","plan","renewal_period","Free agents"] 
 
      # data rows 
    Subscription.includes(:account).where('state != ?','trial').find_in_batches(:batch_size => 300) do |subscriptions|
      subscriptions.each do |sub|
        account = sub.account
        admin_name = "#{account.admin_first_name} #{account.admin_last_name}"
        csv << [account.name, account.full_domain, admin_name,account.admin_email,account.created_at.strftime('%Y-%m-%d'),sub.next_renewal_at.strftime('%Y-%m-%d'),sub.amount,sub.agent_limit,
                sub.subscription_plan.display_name, sub.renewal_period,
                sub.free_agents] 
      end 
    end 
  end
 
    # send it to the browsah
    send_data csv_string, 
            :type => 'text/csv; header=present; charset=utf-8', 
            :disposition => "attachment; filename=customers.csv" 
  end

  
  
  protected
  
   def search(search)
    results = []
    
    unless search.blank?
      domain_mappings = DomainMapping.includes(:shard).where("domain like ? AND portal_id is null", "%#{search}%").limit(30)
      domain_mappings.each do |domain|
        if domain.shard && domain.shard.region == PodConfig["CURRENT_REGION"]
          Sharding.admin_select_shard_of(domain.account_id) do
            Sharding.run_on_replica do
              results << Subscription.includes(:account).find_by(account_id: domain.account_id) 
            end
          end
        end
      end
    end
    results
  end
    
    def redirect_url
      action_name == 'destroy' ? { :action => 'index'} : [:admin, @subscription]
    end
  
  def set_selected_tab
     @selected_tab = :customers
  end

  def check_admin_user_privilege
      check_user_previlege(:accounts)
  end 

  def is_partner_session?
    (params["subdomain"] && params["subdomain"].include?("partner".freeze))
  end

end
