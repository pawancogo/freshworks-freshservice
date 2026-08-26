class Fdadmin::AccountsController < Fdadmin::DevopsMainController

  include Fdadmin::AccountsControllerMethods
  include Helpdesk::ApiMethods
  include Billing::BillingHelper

  before_action :not_uspod?, only: [:account_info, :user_info, :check_user]
  around_action :select_slave_shard , only: [:show, :account_info, :user_info, :mkp_meta_info, :multi_acc_msp_summary, :task_usage, :show_domain, :addons_list]
  before_action :verify_mkp_or_freshdesk_signature, only: [:check_domain]
  before_action :marketplace_v2, only: [:check_domain, :user_info, :mkp_meta_info, :account_info, :check_user, :task_usage]
  before_action :verify_mkp_signature, only: [:user_info, :mkp_meta_info, :account_info, :check_user, :task_usage]
  skip_before_action :verify_signature, only: [:user_info, :mkp_meta_info, :account_info, :check_domain, :check_user, :task_usage]
  before_action :verify_domain_mapping, only: [:check_domain]
  before_action :check_domain_not_uspod?, only: [:check_domain], if: -> { @marketplace_v2 }
  around_action :select_account_master_shard, except: [:show, :whitelist, :change_domain_url, :enable_outgoing_email, :user_info, :mkp_meta_info, :account_info, :multi_acc_msp_summary, :check_domain, :unblock_account, :task_usage, :show_domain]
  around_action :select_master_shard , only: [:add_day_passes, :add_feature, :single_sign_on, :remove_feature, :change_account_name, :check_user]
  before_action :check_flag, only: [:add_flag, :remove_flag]
  before_action :check_api_new_limit, only: [:change_api_v2_limit, :change_api_limit]
  before_action :auto_recharge_allowed?, only: [:auto_recharge]

  def show
    account_summary = {}
    account = Account.fetch_by_id(params[:account_id]).make_current
    temp_features = account.flags ? account.flags.keys : []
    shard_info = ShardMapping.fetch_by_account_id(account.id)
    account_summary[:shard] = shard_info.shard_name
    account_summary[:shard_status] = ShardMapping::STATUS_CODE.key(shard_info.status).to_s.humanize.upcase
    account_summary[:pod] = shard_info.pod_info
    account_summary[:api_limit] = account.api_limit_from_cache
    account_summary[:assets] = fetch_assets_details(account)
    account_summary[:api_v2_limit] = account_api_v2_limit
    account_summary[:account_info] = fetch_account_info(account)
    account_summary[:main_portal] = account.main_portal.ssl_enabled
    account_summary[:passes] = account.day_pass_config.available_passes
    account_summary[:contact_details] = { email: account.admin_email , phone: account.admin_phone }
    account_summary[:currency_details] = fetch_currency_details(account)
    account_summary[:subscription] = fetch_subscription_account_details(account)
    account_summary[:subscription_payments] = account.subscription_payments.sum(:amount)
    account_summary[:tickets] = fetch_ticket_details(account)
    account_summary[:multi_product] = account.portals.count > 1
    account_summary[:email] = fetch_email_details(account)
    account_summary[:config_email] = account.all_email_configs.collect
    account_summary[:portals] = fetch_portal_details(account)
    account_summary[:multi_product] = account.portals.count
    account_summary[:sso] = account.main_portal_from_cache.sso_enabled?
    account_summary[:ssl] = account.ssl_enabled? ? "Enabled" : "Disabled"
    account_summary[:custom_ssl] = account.main_portal_from_cache.ssl_enabled ? "Enabled" : "Disabled"
    # account_summary[:invoice_emails] = fetch_invoice_emails(account)
    account_summary[:flags] = Account::FLAGS - temp_features
    account_summary[:remove_flags] = temp_features
    account_summary[:spam_watcher] = SpamWatcher::MonitorAlerts.temporarily_whitelisted_account?(params[:account_id])
    account_summary[:spam_email] = account.spam_email?
    account_summary[:additional_settings] = fetch_additional_settings(account)
    account_summary[:bg] = fetch_bg_details(account)
    account_summary[:account_cancel_revertible_key_exists] = account.account_cancel_revertible_key_exists?
    account_summary[:get_account_cancel_revertible_key] = account.get_account_cancel_revertible_key['time_of_auto_cancel']
    account_summary[:multi_account_msp_enabled] = account.multi_account_msp_enabled?
    account_summary[:account_mode] = fetch_account_mode(account)
    account_summary[:freshid_version] = fetch_freshid_version(account)
    account_summary[:freshid_account_info] = fetch_freshid_account_info(account)
    account_summary[:freshid_integration_enabled] = account.freshid_integration_enabled?
    account_summary[:is_blocked] = (shard_info.status == ShardMapping::STATUS_CODE[:not_found]) ? true : false
    account_summary[:is_new_gen_pm_enabled] = new_gen_pm_enabled?(account)
    account_summary[:total_licenses] = account.subscription.requester_pm_total_licenses.to_i
    account_summary[:used_licenses] = account.subscription.issued_requester_pm_licenses
    account_summary[:ubx_enabled] = true
    account_summary[:journeys_enabled] = account.journeys_enabled?
    account_summary[:ubx_subscription_id] = account.subscription_from_cache.ubx_subscription_id
    account_summary[:allowed_for_esm_addon] = account.allowed_to_add_esm_addon?
    account_summary[:spam_score] = account.ehawk_reputation_score
    account_summary[:billing_site] = account.subscription_from_cache.billing_site
    account_summary[:business_agent_addon_trial_enabled] = account.addon_trial_enabled?(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)
    account_summary[:allowed_for_esm_addon_list] = allowed_esm_addon_reason_list.join('; ')
    account_summary[:instance_list] = get_instance_list
    account_summary[:esign_credits_remaining] = fetch_remaining_esign_credits
    account_summary[:support_agent_configurations] = build_fs_support_configurations(account) if Account.current.er_fw_support_mode?
    account_summary[:support_agents] = get_support_agents(account) if Account.current.er_fw_support_mode?
    respond_to do |format|
      format.json do
        render json: account_summary
      end
    end
  end

  def show_domain
    account_url = {}
    account_url[:domain] = Account.find_by(id: params[:account_id]).full_domain
    respond_to do |format|
      format.json do
        render json: account_url
      end
    end
  end

  def fetch_agents_and_invoice_emails
    @account ||= Account.current
    result = fetch_agents_details(@account) || {}
    result[:invoice_emails] = fetch_invoice_emails(@account)
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def allowed_esm_addon_reason_list
    reason_list = []
    bussiness_addon_reason_list.each do |bussiness_addon|
      reason_list.push(bussiness_addon[:reason]) if !bussiness_addon[:enable]
    end
    reason_list
  end

  def bussiness_addon_reason_list
    [
      {enable: true, reason: 'Account does not have workspaces'},
      {enable: Billing::Constants::SERVICE_DESK_ACCOUNT == fetch_account_mode(account), reason: 'Account is not a service desk account'},
      {enable: Billing::Constants::ALLOWED_SUBSCRIPTION_PLANS.include?(fetch_subscription_account_details(account)[:plan_name]), reason: 'Account is not on Pro/Enterprise plan'}
    ]
  end

  def new_gen_pm_enabled?(account)
    account.fr_pm_enabled? && account.freshid_bundle_id.present? && account.freshid_org_v2_enabled?
  end

  def multi_acc_msp_summary
    account = Account.fetch_by_id(params[:account_id]).make_current
    summary_data = []
    if account.multi_account_msp_enabled?
      orgn = account.organisation
      org_accs = orgn.org_accounts
      org_accs.each do |org_acc|
        Sharding.admin_select_shard_of(org_acc.account_id) do
          Sharding.run_on_replica do
            acc = Account.fetch_by_id(org_acc.account_id)
            acc.make_current
            next unless acc.multi_account_msp_enabled?
            acc_sub = acc.subscription_from_cache
            acc_data = { account_id: acc.id, state: acc_sub.state, plan: acc_sub.subscription_plan.display_name,
                         next_renewal: acc_sub.next_renewal_at.to_fs(:short_day), billing_cycle: acc_sub.renewal_period, agent_limit: acc_sub.agent_limit,
                         subscribed_it_agent_limit: acc_sub.agent_limit, ubx_enabled: true, ubx_subscription_id: acc_sub.ubx_subscription_id,
                         revenue: acc_sub.cmrr
                       }
            summary_data.push(acc_data)
            Account.reset_current
          end
        end
      end
    end
    respond_to do |format|
      freshid_org_uid = account.freshid_v2_sso_migration? ? BaseRedis.get_key(Redis::RedisKeys.key(:freshid_v1_org, orgn.domain)) : orgn&.org_uid
      format.json { render json: { summary: summary_data, org_uid: freshid_org_uid } }
    end
  end

  def win_back_account
    result = {}
    @account.win_back_account
    if !@account.account_cancel_revertible_key_exists?
      result[:status] = "success"
    else
      result[:status] = "error"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def restrict_account
    result = {}
    if @account.subscription.update(state: params[:state])
      SubscriptionNotifier.acc_restriction_notify(@account, current_user, params[:state]).deliver_custom
      result[:status] = "success"
    else
      result[:status] = "error"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def check_flag
    return if params[:flag_name].is_a?(Array)
    result = {}
    flags = Account::FLAGS
    return if flags.include? params[:flag_name]
    result[:status] = "notice"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def add_flag
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    flag_name = params[:flag_name]
    if flag_name.is_a?(Array)
      result.merge!(add_multiple_flag)
    else
      if flag_name.present? and !@account.public_send("#{flag_name}?")
        @account.public_send("enable_#{flag_name}!")
        result[:status] = "success"
      else
        result[:notice] = "notice"
      end
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def blacklist_bg
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    account_additional_settings = @account.account_additional_settings_from_cache

    if params[:blacklist_sidekiq_queues]
      existing_blacklisted_queues = account_additional_settings.additional_settings[:sidekiq]
      if params[:blacklist_sidekiq_queues].present?
        queues_to_add = convert_param_to_array(params[:blacklist_sidekiq_queues])
        # used in the case where we have to retain the already added queues and append the new ones
        if params[:append] && existing_blacklisted_queues.present?
          queues_to_add += existing_blacklisted_queues
          queues_to_add.uniq!
          existing_blacklisted_queues = nil
        end
        account_additional_settings.additional_settings[:sidekiq] = queues_to_add
      else
        account_additional_settings.additional_settings.delete(:sidekiq)
      end
    end

    if account_additional_settings.save
      check_and_poll_from_sqs(existing_blacklisted_queues) if existing_blacklisted_queues # Enqueue poller on queue removal
      result[:status] = "success"
    else
      result[:status] = "error"
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def update_sidekiq_slow
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    account_additional_settings = @account.account_additional_settings_from_cache

    slow_queues = params[:slow_queues]
    if slow_queues
      existing_slow_queues = account_additional_settings.additional_settings[:sidekiq_slow]
      if slow_queues.present?
        queues_to_add = convert_param_to_array(slow_queues)
        # used in the case where we have to retain the already added queues and append the new ones
        if params[:append] && existing_slow_queues.present?
          queues_to_add += existing_slow_queues
          queues_to_add.uniq!
        end
        account_additional_settings.additional_settings[:sidekiq_slow] = queues_to_add
      else
        account_additional_settings.additional_settings.delete(:sidekiq_slow)
      end
    end

    if account_additional_settings.save
      result[:status] = "success"
    else
      result[:status] = "error"
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def update_account_shoryuken_queues
    result = { account_id: @account.id, account_name: @account.name }
    account_additional_settings = @account.account_additional_settings_from_cache
    shoryuken_queues = params[:shoryuken_queues]
    if shoryuken_queues.present?
      account_additional_settings.additional_settings[:shoryuken_queues] = convert_param_to_array(shoryuken_queues)
    else
      account_additional_settings.additional_settings.delete(:shoryuken_queues)
    end
    save_account_additional_settings(account_additional_settings, result)
  end

  def show_account_shoryuken_queues
    result = {}
    result[:account_id] = @account.id
    account_additional_settings = @account.account_additional_settings_from_cache
    result[:account_shoryuken_queues] = account_additional_settings.additional_settings[:shoryuken_queues]
    result[:plan] = get_account_queue_plan
    result[:status] = "success"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def convert_param_to_array(param)
    param.gsub(" ", "").split(",")
  end

  def disable_dispatchr
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
  if @account.dispatcher_observer_disabled?
    key = Redis::RedisKeys.key(:disable_ui_dispatchr_observer, params[:account_id])
    $redis_others.set(key, true)
    result[:status] = "success"
  else
    result[:status] = "notice"
  end
  respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def enable_outgoing_email
    result = {}
    account_id = params[:account_id]
    if(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id))
      BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)
    end
    BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account_id)
    result[:status] = "success"

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def block_outgoing_email
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    account_id = params[:account_id]
    if(BaseRedis::SpamWatcher.sismember?(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account_id))
    BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_WHITELISTED_ACCOUNTS, account_id)
    end

    BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id)
    result[:status] = "success"

    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def unblock_account_outgoing
    result = {}
    account_id = params[:account_id]
    result[:status] = BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account_id) ? "success" : "error"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def remove_flag
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    flag_name = params[:flag_name]
    if flag_name.is_a?(Array)
      result.merge!(remove_multiple_flag)
    else
      if flag_name.present? and @account.public_send("#{flag_name}?")
        @account.public_send("clear_#{flag_name}!")
        result[:status] = "success"
      else
        result[:notice] = "notice"
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def temporary_whitelist
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    duration = params[:spam_watch].to_i
    duration = 86400 unless duration.eql?(86400) || duration.eql?(604800)
    result[:status] = SpamWatcher::MonitorAlerts.whitelist_account_temporarily(params[:account_id], duration) # 'success'/'error' will be returned

    respond_to do |format|
        format.json do
          render json: result
        end
      end
  end

  def select_account_master_shard
    Sharding.admin_select_shard_of(params[:account_id]) do
      @account = Account.fetch_by_id params[:account_id]
      @account.make_current
      yield
    end
  end

  def add_day_passes
    result = { account_id: @account.id, account_name: @account.name, status: 'success' }
    result = process_day_pass_purchase(params[:passes_count].to_i, result) if request.put?
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def toggle_banner
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    enable_banner = (params[:enable_banner] && params[:enable_banner] == "1") ? true : false
    @account.remove_redis_key(:pmt_banner_disable) if enable_banner
    additional_settings = @account.account_additional_settings_from_cache.additional_settings.merge({pmt_banner_enabled: enable_banner})
    if @account.account_additional_settings.update_attribute(:additional_settings, additional_settings)
      result[:status] = "success"
    else
      result[:status] = "notice"
    end
    Account.reset_current_account
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def change_api_v2_limit
    result = {}
    key = Redis::RedisKeys.key(:account_api_limit, @account.id)
    $rate_limit.set(key, @new_limit)
    SidekiqWorker.enqueue(UpdateFluffy, { account_id: @account.id, action: "update_account", granularity: "HOUR"})
    result[:status] = "success"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def change_api_limit
    result = {}
    @account.account_additional_settings_from_cache.update_attribute(:api_limit, @new_limit)
    @account.clear_api_limit_cache
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    result[:status] = "success"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def change_currency
    result = {account_id: @account.id, account_name: @account.name}
    begin
      result[:status], result[:message] = switch_currency_ubx
    rescue
      result[:status] = "notice"
    end
    Account.reset_current_account
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def add_feature
    result = {}
    result[:account_id] = @account.id
    result[:account_name] = @account.name
    if params[:feature_name].is_a?(Array)
      result.merge!(add_multiple_feature)
    else
      begin
        render json: { status: "notice"}.to_json and return if @account.features?(params[:feature_name])
        @account.features.safe_send(params[:feature_name]).save
        result[:status] = "success"
      rescue
        result[:status] = "error"
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def remove_feature
    result = { account_id: @account.id , account_name: @account.name }
    if params[:feature_name].is_a?(Array)
      result.merge!(remove_multiple_feature)
    else
      begin
        render json: { status:  "notice" }.to_json and return if !@account.features?(params[:feature_name])
        feature = @account.features.safe_send(params[:feature_name])
        result[:status] = "success" if feature.destroy
      rescue
        result[:error] = "error"
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def change_domain_url
    result = {}
    res, _, _ = ServiceObjects::Account::ChangeUrl.new(params[:domain_name], params[:new_url]).perform
    if res
      result[:status] = "success"
    else
      result[:status] = "error"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def change_account_name
    result = { account_id: @account.id , account_name: @account.name }
    @account.name = params[:account_name]
    if @account.save
      result[:status] = "success"
    else
      result[:status] = "error"
    end
    respond_to do |format|
      format.json do
        render :json => result
      end
    end
  end

  def whitelist
    result = {:account_id => params[:account_id]}
    $spam_watcher.set("#{params[:account_id]}-","true")
    result[:status] = :success
    respond_to do |format|
      format.json do
        render :json => result
      end
    end
  end

  def single_sign_on
    sso_link = ""
    account_id = params[:account_id]
    account = Account.fetch_by_id(account_id)
    portal = account.main_portal_from_cache
    manager = account.account_managers.last
    sso_link = "https://#{account.full_domain}/login/sso?name=#{manager.name}&email=#{manager.email}&hash=#{Digest::MD5.hexdigest(manager.name+manager.email+portal.shared_secret)}"
      respond_to do |format|
        format.json do
          render json: { url: sso_link , status: "success" , account_id: account.id , account_name: account.name }
        end
      end
  end

  # Marketplace api end point code starts

  def user_info
    account = Account.fetch_by_id(params[:account_id]).make_current
    user = account.users.find_by(id: params[:user_id])
    return head :not_found unless user
    if @marketplace_v2
      user_data = Fdadmin::UserBlueprint.render_as_hash(user, {view: :user_info})
    else
      user_data = {name: user.name, email: user.email, avatar_url: user.avatar_url}
    end
    render_response(user_data)
  end

  def mkp_meta_info
    account = Account.find_by(freshid_account_id: params[:fid_account_id]).make_current
    user = account.users.find_by(email: params[:email])
    if user
      @response_data = Fdadmin::UserBlueprint.render_as_hash(user, {view: :mkp_meta_info, domain_name: account.full_domain})
      render json: @response_data
    else
      head :not_found
    end
  end

  def check_user
    account = Account.fetch_by_id(params[:account_id]).make_current
    user_filter = {}
    user_filter.merge!({email: params[:email]}) if params[:email].present?
    if params[:uuid].present?
      authorization = account.authorizations.find_by(uid: params[:uuid])
      user_filter.merge!({ id: authorization&.user_id })
    end
    user = account.users.find_by(user_filter) if user_filter.present?
    if user
      @response_data = Fdadmin::UserBlueprint.render_as_hash(user, {view: :user_info})
      render json: @response_data
    else
      head 404
    end
  end

  def account_info
    account = Account.fetch_by_id(params[:account_id]).make_current
    if @marketplace_v2
      account_data = Fdadmin::AccountBlueprint.render_as_hash(account, {view: :account_info})
    else
      account_data = {name: account.name, full_domain: account.full_domain, support_email: account.admin_email, state: account.subscription&.state, reply_emails: account.all_email_configs.pluck(:reply_email)}
    end
    render_response(account_data)
  end

  def check_domain
    response = { domain_exist: true }
    if @marketplace_v2
      select_slave_shard do
        account = Account.fetch_by_id(@domain_mapping.account_id).make_current
        @response_data = Fdadmin::AccountBlueprint.render_as_hash(account, {view: :account_info})
      end
      @response_data.merge!(response)
      render json: @response_data
    else
      response[:account_id] = @domain_mapping.account_id
      render json: response
    end
  end

  def toggle_premium_support
    response = {
      account_id: @account.id,
      account_name: @account.name,
      status: 'notice'
    }
    response[:status] = 'success' if @account.account_additional_settings.update_additional_settings({ premium_support_enabled: params[:enable_premium_support] == '1' })
    Account.reset_current_account
    render json: response
  end

  def block_account
    account = Account.fetch_by_id(params[:account_id]).make_current
    account.block_account
    Account.reset_current_account
    response = {status: "success"}
    respond_to do |format|
      format.json { render json: response }
    end
  end

  def unblock_account
    account_id = params[:account_id]
    reset_account_state(account_id)
    response = {status: "success"}
    respond_to do |format|
      format.json { render json: response }
    end
  end

  def task_usage
    Account.fetch_by_id(params[:account_id]).make_current
    connector_apps_tasks = fetch_workato_client.task_usage
    if connector_apps_tasks.present?
      Account.reset_current_account
      @response = connector_apps_tasks
      render json: @response
    else
      @error = BaseError.new(:account_not_found)
      render json: @error, status: :not_found
    end
  end

  def addons_list
    account = Account.fetch_by_id(params[:account_id]).make_current
    addons = account.account_addons.values.map do |attrs|
      {
        name: attrs[:addon_object].name,
        amount: attrs[:addon_object].amount,
        quantity: attrs[:quantity],
        renewal_period: attrs[:addon_object].renewal_period,
        addon_type: attrs[:addon_object].addon_type
      }
    end
    render json: { status: "success", addons: addons }
  end

  private

  def not_uspod?
    pod_info = ShardMapping.fetch_by_account_id(params[:account_id])&.pod_info
    if pod_info && pod_info != PodConfig['CURRENT_POD']
      if %w[check_user check_domain].include?(params[:action])
        url = safe_send("#{params[:action]}_v2_api_url", pod_info)
      else
        api_end_point = params[:user_id] ? "account/#{params[:account_id]}/user/#{params[:user_id]}" : "accounts/#{params[:account_id]}"
        url = "https://#{AppConfig['freshops_subdomain'][pod_info]}.#{AppConfig['base_domain'][Rails.env]}/freshapps/#{api_end_point}.json?source=#{params['source']}&digest=#{generate_mkp_md5_digest(source_qp_hash)}"
      end
      Rails.logger.info("URL ::: #{url}")
      response = HTTParty.get(url, :timeout => 15)
      Rails.logger.info("URL ::: #{response&.inspect}")
      render :json => response  and return
    end
  end

  def source_qp_hash
    { source: params['source'] }
  end

  def check_api_new_limit
    @new_limit = params[:new_limit].to_i
    render json: {status: "error"} if @new_limit > APPROVED_MAX_API_LIMIT
  end

  def check_user_v2_api_url(pod_info)
    api_end_point = "accounts/#{params[:account_id]}/users"
    url = base_v2_api_url(api_end_point, pod_info)
    url_query_param = "&email=#{params[:email]}" if params[:email].present?
    url_query_param = "#{url_query_param}&uuid=#{params[:uuid]}" if params[:uuid].present?
    url = "#{url}#{url_query_param}" if url_query_param
    url
  end

  def check_domain_v2_api_url(pod_info)
    api_end_point = "accounts"
    url = base_v2_api_url(api_end_point, pod_info)
    url_query_param = "&domain=#{params[:domain]}" if params[:domain].present?
    url = "#{url}#{url_query_param}" if url_query_param
    url
  end

  def base_v2_api_url(api_end_point, pod_info)
    "https://#{AppConfig['freshops_subdomain'][pod_info]}.#{AppConfig['base_domain'][Rails.env]}/freshapps/#{api_end_point}.json?source=#{params['source']}&digest=#{generate_mkp_md5_digest(source_qp_hash)}"
  end

  def reset_account_state(account_id)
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

  def account_api_v2_limit
    account_api_min_limit || plan_api_min_limit || default_api_min_limit
  end

  def check_domain_not_uspod?
    params[:account_id] = @domain_mapping.account_id
    not_uspod?
  end

  def verify_domain_mapping
    render json: { error: 'Domain parameter missing'.freeze } and return unless params[:domain]
    @domain_mapping = DomainMapping.find_by(domain: params[:domain])
    head :not_found and return unless @domain_mapping
  end

  def add_multiple_flag
    data = @account.account_additional_settings.flags || {}
    valid_flags = Account::FLAGS & params[:flag_name]
    return { status: "error", flags: params[:flag_name] } if valid_flags.empty?
    invalid_flags = params[:flag_name] - valid_flags
    valid_flags.each_with_object(data) { |feature| data[feature] = true }
    @account.account_additional_settings.flags = data.presence
    @account.account_additional_settings.save!
    invalid_flags.empty? ? { status: "success" } : { status: "notice", flags: invalid_flags }
  end

  def remove_multiple_flag
    data = @account.account_additional_settings.flags || {}
    valid_flags = Account::FLAGS & params[:flag_name]
    return { status: "error", flags: params[:flag_name] } if valid_flags.empty?
    invalid_flags = params[:flag_name] - valid_flags
    valid_flags.each_with_object(data) { |feature| data[feature] = false }
    @account.account_additional_settings.flags = data.presence
    @account.account_additional_settings.save!
    invalid_flags.empty? ? { status: "success" } : { status: "notice", flags: invalid_flags }
  end

  def add_multiple_feature
    invalid_flags = []
    params[:feature_name].each do|flags|
      begin
        @account.features.safe_send(flags).save
      rescue
        invalid_flags.push(flags)
      end
    end
    invalid_flags.empty? ? { status: "success" } : { status: "notice", flags: invalid_flags }
  end

  def remove_multiple_feature
    invalid_flags = []
    params[:feature_name].each do|flags|
      begin
        feature = @account.features.safe_send(flags)
        feature.destroy
      rescue
        invalid_flags.push(flags)
      end
    end
    invalid_flags.empty? ? { status: "success" } : { status: "notice", flags: invalid_flags }
  end

  def render_response(data)
    render json: data
  end

  def get_account_queue_plan
    subscription = Account.current.subscription_from_cache
    queue_plan = case
                 when subscription.free?
                   'free'
                 when subscription.active? && SubscriptionPlan::SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE.key?(subscription.subscription_plan_id)
                   SubscriptionPlan::SUBSCRIPTION_PLAN_ID_VS_QUEUE_TYPE[subscription.subscription_plan_id].to_s
                 when subscription.suspended?
                   'global'
                 else
                   'trial'
    end
    queue_plan
  end

  def save_account_additional_settings(account_additional_settings, result)
    if account_additional_settings.save
      result[:status] = 'success'
      result[:account_queue_plans] = generate_account_queue_plans(account_additional_settings)
    else
      result[:status] = 'error'
    end
    # will give response like { 'status' : 'success' , 'account_queue_plans' : ['trial']} if a queue is marked as shoryuken queue and it is not a slow queue
    # will give response like { 'status' : 'success' , 'account_queue_plans' : ['trial', 'slow']} if a queue is marked as shoryuken queue and it is also a slow queue
    respond_to do |format|
      format.json { render json: result }
    end
  end

  def generate_account_queue_plans(account_additional_settings)
    sidekiq_slow_queues = account_additional_settings.additional_settings[:sidekiq_slow] || []
    shoruken_queues = account_additional_settings.additional_settings[:shoryuken_queues] || []
    shoryuken_slow_queues = (sidekiq_slow_queues) & (shoruken_queues)
    shoryuken_non_slow_queues = (shoruken_queues) - (sidekiq_slow_queues)
    account_queue_plans = []

    account_queue_plans.push('slow') if shoryuken_slow_queues.any? || slow_queue_plan?(sidekiq_slow_queues, shoruken_queues)
    account_queue_plans.push(get_account_queue_plan) if shoryuken_non_slow_queues.present? || shoryuken_slow_queues.blank?

    # will return an array like ['trial'] if the account has a queue which is marked as shoryuken queue and it is not a slow queue
    # will return an array like ['trial', 'slow'] if the account has a queue which is marked as shoryuken queue and it is not a slow queue
    account_queue_plans
  end

  def slow_queue_plan?(sidekiq_slow_queues, shoruken_queues)
    (sidekiq_slow_queues).any?
  end
end
