class SubscriptionAdmin::AccountToolsController < ApplicationController
  include ModelControllerMethods
  include AdminControllerMethods
  include Redis::RedisKeys
  include Redis::ReportsRedis
  include Cache::Memcache::GlobalBlacklistIp

  before_action :set_selected_tab , :load_obj
  before_action :check_whitelist_ip_privilege , only: [:whitelist_ip, :remove_whitelisted_ip]
  skip_before_action :check_admin_user_privilege , only: [ :check_import_limit]

  def index
    @blacklisted_ip_pagination = blacklisted_ips.ip_list.paginate( page: params[:page], per_page: 5) if blacklisted_ips.ip_list
    @whitelisted_ip_pagination = @whitelisted_ips.paginate( page: params[:page], per_page: 5)
    @whitelisted_domain_pagination = @whitelisted_domains.paginate( {page: params[:page], per_page: 5} )
    @reserve_domains = Account.get_reserved_domains_from_redis.try( :paginate, {page: params[:page], per_page: 10} )
  end

  def add_reserved_domain
    reserve_domain = params[:reserved_domain].downcase.gsub(' ','')
    if(reserve_domain.empty? )
      flash[:notice] = "Domain Name Should not be empty!!"
    elsif( Account.fetch_by_full_domain( "#{reserve_domain}.#{AppConfig[:base_domain][Rails.env]}") || ( $redis_others.sismember(Itil::RedisKeys::RESERVED_DOMAINS, reserve_domain)))
      flash[:notice] = "Domain Name is Reserved, Choose some other Domain!"
    else
      $redis_others.SADD(Itil::RedisKeys::RESERVED_DOMAINS, reserve_domain)
      flash[:notice] = "Domain Reserved successfully!"
    end
    redirect_back(fallback_location: root_path)
  end

  def regenerate_reports_data
  	# return if params[:account_id].nil? || params[:start_date].nil? || params[:end_date].nil?
		
		(params[:start_date].to_date).upto(params[:end_date].to_date) do |day|
			add_to_reports_set(REPORT_STATS_REGENERATE_KEY % {:account_id => params[:account_id]}, day)
		end

    respond_to do |format|
      format.json { render :json => 'success' }
    end
  end

  def update_global_blacklist_ips
    @item = GlobalBlacklistedIp.first
    @item.ip_list = Array.wrap(params["ip_list"])
    if current_user.has_role?(:blacklist_ip) && @item.save
      flash[:notice] = "Global Blacklist IP's updated"
      redirect_to action: 'index'
    else
      flash[:notice] = @item.errors.full_messages[0] || "Update failed"
      redirect_to action: 'index'
    end
  end

  def whitelist_ip
    ip = params["whitelist_ip_url"]
    if IPAddress.valid_ipv4?(ip) || IPAddress.valid_ipv6?(ip)
      GlobalBlacklistedIp.add_to_whitelist(ip)
      @item = GlobalBlacklistedIp.first
      @item.ip_list.delete(ip)
      @item.save
      flash[:notice] = "Whitelisted IP added successfully"
    else
      flash[:notice] = "Invalid Ip"
    end
    redirect_to action: 'index'
  end

  def whitelist_domain
    domain = params["whitelist_domain_url"]
    if(domain.empty? )
      flash[:notice] = "Domain Name Should not be empty!!"
    elsif( BaseRedis.sismember?(Itil::RedisKeys::ALLOWED_IMPORT_DOMAINS, domain))
      flash[:notice] = "Domain Name is already whitelisted"
    else
      BaseRedis.sadd(Itil::RedisKeys::ALLOWED_IMPORT_DOMAINS, domain)
      flash[:notice] = "Domain whitelisted successfully!"
    end
    redirect_back(fallback_location: root_path)
  end

  def remove_whitelist_domain
    domain = params["remove_whitelisted_domain"]
    BaseRedis.srem(Itil::RedisKeys::ALLOWED_IMPORT_DOMAINS, domain)
    flash[:notice] = "Domain removed from whitelist successfully!"
    redirect_back(fallback_location: root_path)
  end

  def check_whitelisted_ip
    ip = params["ip"]
    result = Hash.new
    result[:whitelisted] = GlobalBlacklistedIp.whitelisted_ip?(ip)
    respond_to do |format|
      format.json { render json: result }
    end
  end

  def remove_whitelisted_ip
    if GlobalBlacklistedIp.remove_from_whitelist(params["whitelist_ip_url"])
      flash[:notice] = "Whitelisted IP removed successfully"
    else
      flash[:notice] = "Whitelisted IP removal failed or This ip is not whitelisted yet"
    end
    redirect_to action: 'index'
  end

  def load_obj
    @blacklisted_ips = blacklisted_ips
    @whitelisted_ips = GlobalBlacklistedIp.all_whitelisted_ips
    @whitelisted_domains = BaseRedis.smembers(Itil::RedisKeys::ALLOWED_IMPORT_DOMAINS)
  end

  def whitelist_contact_import
    if $redis_others.set("ACCOUNT_WHITELIST:%{account_id}" % {:account_id => params[:account_id]},true)
      flash[:notice] = "Accout whitelisted successfully"
    else
      flash[:notice] = "Account whitelist could not be processed"
    end
    redirect_back(fallback_location: root_path)
  end

  def whitelist_signup_ip
    ip = params[:signup_ip]
    hash = "whitelist"+(ip.gsub(".","").to_i%1000).to_s
    $rate_limit_store.hset(hash, ip, true)
    flash[:notice] = "Whitelisted successfully"
    redirect_to action: :index
  end

  def unblock_domain_for_signup
    $spam_watcher.lrem(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, 0, params[:signup_domain])
    flash[:notice] = "Domain unblocked successfully"
    redirect_to action: :index
  end

  def reset_failed_login
    select_account do
      if(user = User.find_by(email: params[:user_email]))
        if user.failed_login_count >= User::CONSECUTIVE_FAILED_LOGIN_ATTEMPTS # consecutive_failed_logins_limit has been set to 10 in user_sessions.rb
          user.update_columns(failed_login_count: 0)
          flash[:notice] = "Failed login count has been reset"
        else
          flash[:notice] = "User's failed login has not reached limit, not resetting"
        end
      else
        flash[:notice] = "Invalid user"
      end
    end
  end

  def remove_data_import
    select_account do
      import = Admin::DataImport.where(source: params[:type].to_i).first
      if(import)
        import.destroy
        flash[:notice] = "Import instance has been removed"
      else
        flash[:notice] = "Such an import does not exist"
      end
    end
  end

  def reset_domain_cache
    account_domain= params[:account_domain]
    key = MemcacheKeys.key(:account_by_full_domain, account_domain)
    flash[:notice] = (MemcacheKeys.delete_from_cache(account_domain.to_s) && MemcacheKeys.delete_from_cache(key)) ? "Cleared cache successfully" : "There is no such domain,try again."
    redirect_to action: :index
  end

  # def remove_admin_import_key
  #   (BaseRedis::SpamWatcher.remove_key(Import::Constants::ADMIN_IMPORT_RUNNING) == 1 ) ? flash[:notice] = "Admin Import running key removed" : flash[:notice] = "Import Key does not exists"
  #   redirect_back(fallback_location: root_path)
  # end

  def check_import_limit
    result = {:status => true}
    if BaseRedis::SpamWatcher.hlen(Import::Constants::IMPORT_SET) >= Import::Constants::MAX_IMPORT_LIMIT
      flash[:notice] = "Number of imports currently running is exceeds the limit, Please try again after some time"
      result[:status] = false
    end
    respond_to do |format|
      format.json { render json: result}
    end
  end

  protected
    def set_selected_tab
       @selected_tab = :tools
    end  

    def check_admin_user_privilege
      check_user_previlege(:tools)
    end 

    def check_whitelist_ip_privilege
      check_user_previlege(:whitelist_ip)
    end

  private
    def select_account(&block)
      begin
        Sharding.admin_select_shard_of(params[:account_id].to_i) do
          account = Account.fetch_by_id(params[:account_id].to_i)
          account.make_current
          yield
        end
      rescue => e
        flash[:notice] = "Account not found"
      end
      redirect_back(fallback_location: root_path)
    end
end