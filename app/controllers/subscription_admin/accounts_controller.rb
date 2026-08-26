# frozen_string_literal: true
class SubscriptionAdmin::AccountsController < ApplicationController

  include AdminControllerMethods
  include Helpdesk::ToggleEmailNotification
  include Billing::BillingHelper

  NAME_REGEX = /(\A(?=.*?[a-z])(?!.*--)[a-z\d]+[a-z\d-]*[a-z\d]+)\Z/ # It should only allow Small case Alphabets, Digits and Hyphen(-)
  SIDEKIQ_ALL_QUEUES = "*"

  before_action :pod_redirection, only: [:show]
  around_action :select_account_shard, only: [:show, :schema_less_notes_count]
  around_action :select_account_master_shard, except: [:show, :unblock_account, :whitelist, :change_url,
    :schema_less_notes_count, :enable_outgoing_email]
  before_action :day_passes_access_check, only: [:add_day_passes]
  before_action :manage_account_access_check , only: [ :change_account_name, :change_url]
  before_action :manage_admin_access_check , only: [:block_account, :temporary_whitelist]
  before_action :manage_account_flags, only: [ :remove_flag, :add_flag, :add_feature, :remove_feature]

  def show
   @account = Account.fetch_by_id(params[:id])
   @account.make_current  
   @currencies = Subscription::Currencies::Constants::BILLING_CURRENCIES.reject {|currency| currency == currency_name}
   @shard_name = ActiveRecord::Base.current_shard_selection.shard
   @shard_status = ShardMapping::STATUS_CODE.key(@shard_mapping.status).to_s.humanize.upcase
   if @shard_mapping.status == ShardMapping::STATUS_CODE[:not_found]
     @blocked_account = true 
   else
     @blocked_account = false
   end
 end

 def switch_currency
   check_user_previlege(:switch_currency)
   if valid_currency?
     begin
       notice_message = switch_currency_ubx
     rescue => e
       notice_message = "Currency Migration Failed -> Reason: #{e.message}"
     end
  else
    notice_message = "Invalid currency. Please choose the valid currency"
  end
  flash[:notice] = notice_message  || "Currency Migration Failed due to Some Reason. Report to devops team"
  redirect_back(fallback_location: root_path)
end

def add_day_passes
  process_day_pass_purchase(params[:passes_count].to_i) if request.post? and params[:passes_count].present?
  redirect_back(fallback_location: root_path)
end

def add_feature
  if !@account.features_included?(params[:feature_name].to_sym)
    feature = @account.features.safe_send(params[:feature_name])
    if feature.create
      flash[:notice] = "Feature added"
    else
      flash[:notice] = "Unable to add feature"
    end
  else
    flash[:notice] = "Feature is already added for this account"
  end
  redirect_back(fallback_location: root_path)
end

def remove_feature
  if @account.features_included?(params[:feature_name].to_sym)
    feature = @account.features.safe_send(params[:feature_name])
    if feature.destroy
      flash[:notice] = "Feature removed"
    else
      flash[:notice] = "Unable to remove feature"
    end
  else
    flash[:notice] = "The account doesn't have the feature - #{params[:feature_name]}"
  end
  redirect_back(fallback_location: root_path)
end

def change_api_limit
  check_root_user?
  @account.account_additional_settings_from_cache.update_attribute(:api_limit, params[:api][:limit].to_i)
  @account.clear_api_limit_cache
  flash[:notice] = "Successfully changed to API Limit to #{params["api"]["limit"]}"
  redirect_back(fallback_location: root_path)
end

def schema_less_notes_count 
  check_root_user?
  account = Account.fetch_by_id params[:account_id]
  result = account.schema_less_notes.where("cc_emails is not null or bcc_emails is not null")
  flash[:notice] = "Notes Count:-->#{result.count}"
  redirect_back(fallback_location: root_path)
end

def change_account_name
  @account.name = params[:account_name]
  if @account.save
    flash[:notice] = "Successfully changed"
  else
    flash[:notice] = "Unable to change the name, Errors:: #{@account.errors}"
  end
  redirect_back(fallback_location: root_path)
end

def win_back_account
  @account.win_back_account
  if !@account.account_cancel_revertible_key_exists?
    flash[:notice] = "Yaay!!! Account cancel has been reverted..."
  else
    flash[:notice] = "Unable to revert Account cancel..."
  end
  redirect_back(fallback_location: root_path)
end

def multi_acc_msp_summary
  if @account.multi_account_msp_enabled?
    orgn = @account.organisation
    org_accs = orgn.org_accounts
    summary_data = []
    org_accs.each do |org_acc|
      Sharding.admin_select_shard_of(org_acc.account_id) do
        Sharding.run_on_replica do
          acc = Account.fetch_by_id(org_acc.account_id)
          acc.make_current
          acc_sub = acc.subscription_from_cache
          acc_data = { account_id: acc.id, state: acc_sub.state, plan: acc_sub.subscription_plan.name,
                       next_renewal: acc_sub.next_renewal_at.to_fs(:short_day), billing_cycle: acc_sub.renewal_period,
                       account_url: admin_account_url(acc.id), agent_limit: acc_sub.agent_limit,
                       ubx_subscription_id: acc_sub.ubx_subscription_id, ubx_enabled: true, revenue: acc_sub.cmrr
                     }
          summary_data.push(acc_data)
          Account.reset_current
        end
      end
    end
    respond_to do |format|
      format.json { render json: { summary: summary_data, org_uid: orgn.org_uid } }
    end
  end
end

def unblock_account
  reset_account_state
  redirect_back(fallback_location: root_path)
end

def restrict_account
    if @account.subscription.update(state: params[:state])
      SubscriptionNotifier.acc_restriction_notify(@account, current_user, params[:state]).deliver_custom
      flash[:notice] = "Successfully updated the account state to '#{@account.subscription.state.capitalize}'"
    else
      flash[:notice] = "Updation Failed - #{@account.subscription.errors.full_messages.to_sentence}"
      Rails.logger.debug "Updation Failed - #{@account.subscription.errors.full_messages.to_sentence}"
    end
    Account.reset_current_account
    redirect_back(fallback_location: root_path)
end
  
def toggle_banner
    enable_banner = (params[:enable_banner] && params[:enable_banner] == "1") ? true : false
    @account.remove_redis_key(:pmt_banner_disable) if enable_banner
    additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({:pmt_banner_enabled => enable_banner})
    if @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
      flash[:notice] = "Successfully toggled the payment reminder banner"
    else
      flash[:notice] = "Toggle banner Failed - #{@account.account_additional_settings.errors.full_messages.to_sentence}"
      Rails.logger.debug "Toggle banner Failed - #{@account.account_additional_settings.errors.full_messages.to_sentence}"
    end
    Account.reset_current_account
    redirect_back(fallback_location: root_path)
end

def block_account
  @account.make_current
  if @account.subscription.trial? or check_root_user?
    @account.block_account
  end
  Account.reset_current_account
  #$spam_watcher.del("#{params[:account_id]}-")
  redirect_back(fallback_location: root_path)
end

def disable_dispatchr
  if @account.dispatcher_observer_disabled?
    key = Redis::RedisKeys.key(:disable_ui_dispatchr_observer, params[:account_id])
    $redis_others.set(key, true)
    flash[:notice] = "Successfully Removed Observer's and dispatch'r for this Account"
  else
    flash[:notice] = "Cannot disable since customer is not migrated to GWE" 
  end
  redirect_back(fallback_location: root_path)
end 

def whitelist
  $spam_watcher.set("#{params[:account_id]}-","true")
  redirect_back(fallback_location: root_path)
end

def change_url
  res, msg, new_url = ServiceObjects::Account::ChangeUrl.new(params[:old_url], params[:new_url]).perform
  if res
    flash[:notice] = "Successfully changed the url"
  else
    flash[:notice] = msg || "Error in changing the URL"
  end
  redirect_back(fallback_location: root_path)
end

def enable_outgoing_email
    account_id = params[:id] 
    if(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id))
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)
    end
    BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS,account_id)
    flash[:notice] = "Outgoing emails enabled Successfully"
    redirect_back(fallback_location: root_path)
end

def block_outgoing_email
  account_id = params[:id]
  if(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account_id))
    BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account_id)
  end
  
  BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)

  flash[:notice] = "Outgoing emails blocked Successfully"
  redirect_back(fallback_location: root_path)
end

def blacklist_bg
  account = Account.fetch_by_id(params[:account_id]).make_current
  account_additional_settings = account.account_additional_settings_from_cache
  if params[:blacklist_sidekiq_queues]
    existing_blacklisted_queues = account_additional_settings.additional_settings[:sidekiq]
    if params[:blacklist_sidekiq_queues].present?
      account_additional_settings.additional_settings[:sidekiq] = convert_param_to_array(params[:blacklist_sidekiq_queues])
    else
      account_additional_settings.additional_settings.delete(:sidekiq)
    end
  end
  if account_additional_settings.save
    check_and_poll_from_sqs(existing_blacklisted_queues) if existing_blacklisted_queues # Enqueue poller on queue removal
    flash[:notice] = "Blacklist updated"
  else
    flash[:notice] = "Error in blacklist update, Errors:: #{account_additional_settings.errors}"
  end
  redirect_back(fallback_location: root_path)
end

def temporary_whitelist
  duration = params[:spam_watch][:duration].to_i
  duration = 86400 unless duration.eql?(86400) || duration.eql?(604800)
  SpamWatcher::MonitorAlerts.whitelist_account_temporarily(params[:id], duration)
  redirect_back(fallback_location: root_path)
end

def add_flag
  flag_name = params[:flag_name]
  if flag_name.present? and !@account.public_send("#{flag_name}?")
    @account.public_send("enable_#{flag_name}!")
    flash[:notice] = "Flag added"
  else
    flash[:notice] = "Flag is already added for this account"
  end
  redirect_back(fallback_location: root_path)
end

def remove_flag
  flag_name = params[:flag_name]
  if flag_name.present? and @account.public_send("#{flag_name}?")
    @account.public_send("clear_#{flag_name}!")
    flash[:notice] = "Flag removed"
  else
    flash[:notice] = "Flag could not be removed for this account"
  end
  redirect_back(fallback_location: root_path)
end

private

  def switch_currency_ubx
    response = Billing::Service::SubscriptionService.switch_currency(params[:currency])
    return JSON.parse(response.body).dig('message') if response.code != 200 # in case failed due to any reason in UBX
    switch_currency_fs
    subscription = JSON.parse(response.body).deep_symbolize_keys
    failed_addons = subscription.dig(:subscription, :failed_addons)
    if failed_addons.blank?
      message = Subscription::Currencies::Constants::SWITCH_CURRENCY_SUCCESS_MESSAGE
    else
      failed_addon_ids = failed_addons.map { |addon| addon[:id] }
      show_currency = ( failed_addons.first[:failure_code] == Subscription::Currencies::Constants::ADDON_NOT_FOUND_FOR_NEW_CURRENCY ) ? params[:currency] : currency_name
      message = Subscription::Currencies::Constants::SWITCH_CURRENCY_FAILD_MESSAGE[failed_addons.first[:failure_code].to_sym]
      message += "(#{show_currency}):" + "#{failed_addon_ids.join(',')}"
    end
    message
  end

  def switch_currency_fs
    subscription = @account.subscription
    Rails.logger.info "Currency Changed from #{currency_name} to #{params[:currency]} and UbxSubscriptionId:#{subscription.ubx_subscription_id}, CustomerID: #{subscription.customer_id}"
    subscription.set_billing_params(params[:currency])
    subscription.attributes = {customer_id: nil, ubx_subscription_id: nil}
    subscription.sneaky_save_and_clear_cache
    @account.clear_ubx_vendor_id_from_cache
  end

def pod_redirection
  @shard_mapping = ShardMapping.lookup_with_account_id(params[:id])
  raise ActiveRecord::RecordNotFound  if @shard_mapping.nil?
  if us_pod? && current_pod != @shard_mapping.pod_info #Redirection shown only in Golabl Pod Admin(US)
    @region = CommonConstants::POD_NAME_REGION_MAP[@shard_mapping.pod_info]
    render :template => 'subscription_admin/accounts/pod_redirection'
  end 
end

def convert_param_to_array(param)
  param.gsub(" ", "").split(",")
end

def manage_admin_access_check
 check_user_previlege(:manage_admin)
end

def manage_account_flags
  check_user_previlege(:manage_account_flags)
end

def check_admin_user_privilege
  check_user_previlege(:accounts)
end

def day_passes_access_check
  check_user_previlege(:day_passes)
end 

def manage_account_access_check
  check_user_previlege(:manage_account)
end

def valid_currency? 
  currency_name != params[:currency] and  Subscription::Currencies::Constants::BILLING_CURRENCIES.include?(params[:currency])    
end

def flash_and_redirect(error)
  flash[:error] = error
  redirect_back(fallback_location: root_path)
end

def currency_name
  @currency ||= @account.subscription.currency_name
end

def select_account_master_shard
  Sharding.admin_select_shard_of(params[:id]) do
    @account = Account.fetch_by_id params[:id]
    @account.make_current
    yield 
  end
end

def select_account_shard
  Sharding.admin_select_shard_of(params[:id]) do 
    Sharding.run_on_replica do
      yield 
    end
  end
end

def validate_name(name)
    name.match(NAME_REGEX) 
end

def flash_and_redirect(error)
  flash[:error] = error
  redirect_back(fallback_location: root_path)
end

def reset_account_state(account_id = params[:account_id])
  activate_shard_mapping(account_id)
  sandbox_id = nil
  Sharding.admin_select_shard_of(account_id) do
    @account = Account.fetch_by_id(account_id)
    @account.make_current
    reset_subscription_state(@account)
    sandbox_id = @account.sandbox_account_id if @account.has_sandbox?
    Account.reset_current_account
  end
  reset_account_state(sandbox_id) if sandbox_id
end

def check_and_poll_from_sqs(existing_blacklisted_queues)
  new_queues = params[:blacklist_sidekiq_queues].present? ? convert_param_to_array(params[:blacklist_sidekiq_queues]) : []
  return if new_queues.include?(SIDEKIQ_ALL_QUEUES)
  queues_removed = new_queues.empty? ? SIDEKIQ_ALL_QUEUES : (existing_blacklisted_queues - new_queues)
  return if queues_removed.empty?
  SidekiqWorker.enqueue(BgBlacklistPoller, {queue: queues_removed, skip_processing: params[:skip_processing]})
end
end
