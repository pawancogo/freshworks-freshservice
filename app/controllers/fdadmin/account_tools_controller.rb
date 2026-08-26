# frozen_string_literal: true
class Fdadmin::AccountToolsController < Fdadmin::DevopsMainController

	include Redis::RedisKeys
	include Redis::ReportsRedis
  include Cache::Memcache::GlobalBlacklistIp
  include Fdadmin::PaginationMethods
  WHITELISTING_TIME_PERIODS = [1, 3, 5, 7]

  before_action :find_account_and_user, only: [:generate_cname, :create_certificate, :get_certificate, :delete_certificate]

  def index
    @full_list = blacklisted_ips.ip_list
    ip_list = (params[:full_list] == "true") ? {list: @full_list} : paginated_response
    respond_to do |format|
      format.json do
        render json: ip_list
      end
    end
  end

  def whitelist_account
      account_id = params[:account_id]
      result = {}
      duration = params[:duration].to_i
      result[:status] = case duration.to_i
      when -1
        SpamWatcher::MonitorAlerts.remove_account_from_whitelist(account_id)
      when 0
        SpamWatcher::MonitorAlerts.whitelist_account(account_id)
      when ->(n) { WHITELISTING_TIME_PERIODS.include?(n) }
        SpamWatcher::MonitorAlerts.whitelist_account_temporarily(account_id, duration.day.seconds.to_i)
      else
        'error'
      end
      respond_to do |format|
        format.json do
          render json: result
        end
      end
  end

  def fetch_flags_enabled_on_signups
    result = {}
    begin
      enabled_flags = Erm.config.store.smembers("erm/new_signups").uniq
      status = :ok
      result[:enabled_flags] = enabled_flags
    rescue => e
      status = :bad_request
      Rails.logger.error "fetch_flags_enabled_on_signups - error trace - #{e.message}"
    end
    Rails.logger.info "flags_enabled_on_signups - #{enabled_flags.inspect}"
    render json: result, status: status
  end

  def enable_erm_flags_all_accounts
    input_params = {
      action: :fs_flag_sync,
      erm_flags: params[:payload][:flags],
      user_id: params[:payload][:user_id],
      stack: params[:payload][:stack]
    }
    GlobalSidekiqWorker.enqueue(DbMigrationWorker, input_params)
    head :accepted
  end

  def whitelist_user
    user_id = params[:user_id]
    result = {}
    duration = params[:duration].to_i
    result[:status] = case duration.to_i
    when -1
      SpamWatcher::MonitorAlerts.remove_user_from_whitelist(user_id)
    when 0
      SpamWatcher::MonitorAlerts.whitelist_user(user_id)
    when ->(n) { WHITELISTING_TIME_PERIODS.include?(n) }
      SpamWatcher::MonitorAlerts.whitelist_user_temporarily(user_id, duration.day.seconds.to_i)
    else
      'error'
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def get_import_types
    import_types = Admin::DataImport::IMPORT_TYPE
    respond_to do |format|
      format.json do
        render json: import_types
      end
    end
  end

  def remove_data_import_for_user
    result = {}
    select_account do
      imports = Admin::DataImport.where(account_id: Account.current.id, source: params[:type].to_i) # incase of multiple entries of same type
      if imports.present?
        imports.destroy_all
        result[:status] = "success"
      else
        result[:status] = "error"
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def add_reserved_domain
    result = {}
    reserve_domain = params[:reserved_domain].downcase.gsub(' ', '')
    if(reserve_domain.empty? )
      result[:status] = "empty"
    elsif( Account.fetch_by_full_domain( "#{reserve_domain}.#{AppConfig[:base_domain][Rails.env]}") || ( $redis_others.sismember(Itil::RedisKeys::RESERVED_DOMAINS, reserve_domain)))
      result[:status] = "other"
    else
      $redis_others.SADD(Itil::RedisKeys::RESERVED_DOMAINS, reserve_domain)
      result[:status] = "success"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def add_whitelist_contact_import
    result = {}
    if $redis_others.set("ACCOUNT_WHITELIST:%{account_id}" % {account_id: params[:account_id]}, true)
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

  def reset_failed_login
    result = {}
    result[:status] = "not found"
    select_account do
      if(user = User.find_by(email: params[:user_email]))
        if user.failed_login_count >= User::CONSECUTIVE_FAILED_LOGIN_ATTEMPTS
          user.update_columns(failed_login_count: 0)
          result[:status] = "success"
        else
          result[:status] = "not reached"
        end
      else
        result[:status] = "error"
      end
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def unblock_domain_for_signup
    result = {}
    if remove_keys_from_spam_domain?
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

  def add_whitelist_rate_limiting
    result = {}
    ip = params[:ip_address]
    GlobalSidekiqWorker.enqueue(UpdateFluffy, {ip: ip, action: "whitelist_ip"})
    result[:status] = "success"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def add_domain_reset_cache
    result = {}
    account_domain = params[:account_domain]
    key = MemcacheKeys.key(:account_by_full_domain, account_domain)
    if((MemcacheKeys.delete_from_cache(account_domain.to_s)) && MemcacheKeys.delete_from_cache(key))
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

  def get_reserved_domains
    @full_list = Account.get_reserved_domains_from_redis
    respond_to do |format|
      format.json do
        render json: paginated_response
      end
    end
  end

  def get_whitelisted_ips
    @full_list = GlobalBlacklistedIp.all_whitelisted_ips
    respond_to do |format|
      format.json do
        render json: paginated_response
      end
    end
  end

  def check_blacklist_ip
    result = {}
    item = GlobalBlacklistedIp.first
    blacklisted_ip_list = item.ip_list
    if blacklisted_ip_list.include?(params["ip_list"])
      result = "true"
    else
      result = "false"
    end
    respond_to do |format|
      format.json do
        render json: {status: result}
      end
    end
  end

	def update_global_blacklist_ips
		result = {}
		item = GlobalBlacklistedIp.first
    blacklisted_ip_list = item.ip_list ? item.ip_list : []
    blacklisted_ip_list << params["ip_list"] if !blacklisted_ip_list.include?(params["ip_list"])
    item.ip_list = blacklisted_ip_list
    if item.save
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

  def whitelist_ip
    result = {}
    ip = params["ip_list"]
  if IPAddress.valid_ipv4?(ip) || IPAddress.valid_ipv6?(ip)
    GlobalBlacklistedIp.add_to_whitelist(ip)
    item = GlobalBlacklistedIp.first
    item.ip_list.delete(ip)
    item.save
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

  def remove_whitelist_ip
    result = {}
    if GlobalBlacklistedIp.remove_from_whitelist(params["ip_list"])
      result[:status] = "success"
    else
      result[:success] = "error"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def check_whitelisted_ip
    respond_to do |format|
      format.json { render json: {status: GlobalBlacklistedIp.whitelisted_ip?(params["ip_address"])} }
    end
  end

  def remove_blacklisted_ip
    result = {}
    item = GlobalBlacklistedIp.first
    blacklisted_ip_list = item.ip_list ? JSON.parse(item.ip_list.to_json) : []
    blacklisted_ip_list.delete(params[:whitelist_ip]) if blacklisted_ip_list.include?(params[:whitelist_ip])
    item.ip_list = blacklisted_ip_list
    if item.save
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

  def freshid_v2_migration_summary
    fid_v2_migration_summary = get_org_v2_unmigrated_count
    respond_to do |format|
      format.json do
        render json: fid_v2_migration_summary
      end
    end
  end

  def get_org_v2_unmigrated_count
    BaseRedis.get_full_hash(Redis::RedisKeys::ORG_V2_UNMIGRATED_COUNT).deep_symbolize_keys!
  end

  def mail_freshid_v2_migration_data
    result = {}
    to_email = params[:email]
    email_list = BaseRedis.smembers(Redis::RedisKeys::FID_V2_UNMIGRATED_DATA_EMAIL_LIST)
    if email_list.include?(to_email)
      result[:message] = "Your previous request is already in progress"
      result[:status] = false
    elsif email_list.count >= 10
      result[:message] = "There are many requests for data right now, Please try again later"
      result[:status] = false
    else
      BaseRedis.sadd(Redis::RedisKeys::FID_V2_UNMIGRATED_DATA_EMAIL_LIST, to_email)
      GlobalSidekiqWorker.enqueue(FreshidV2MigrationData, { email: to_email})
      result[:message] = "Org V2 Migration data will be sent to your email shortly!"
      result[:status] = true
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def org_v2_unmigrated_accounts_count
    result = {}
    GlobalSidekiqWorker.enqueue(FreshidV2MigrationData, {})
    result[:status] = "success"
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def update_sidekiq_slow_queue
    result = {}
    if params[:action_type].eql?("add")
      if BaseRedis.sismember?(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, params['queue'])
        result[:msg] = "Mentioned queue is already exist in slow queue list"
      else
        BaseRedis.sadd(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, params['queue'])
        result[:msg] = "Mentioned queue has been added to slow queue successfully"
      end
    else
      unless BaseRedis.sismember?(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, params['queue'])
        result[:msg] = "Mentioned queue is not exist in the slow queue list"
      else
        BaseRedis.srem(Redis::RedisKeys::BG_BLACKLIST_SLOW_QUEUES, params['queue'])
        result[:msg] = "Mentioned queue has been removed from slow queue successfully"
      end
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def update_shoryuken_queues
    result = {}
    if params[:action_type].eql?("add")
      BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, params['queue'])
      result[:msg] = "Mentioned queue has been added to shoryuken queues successfully"
    else
      BaseRedis.srem(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, params['queue'])
      result[:msg] = "Mentioned queue has been removed from shoryuken queues successfully"
    end

    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def show_shoryuken_queues
    result = {}
    result[:msg] = BaseRedis.smembers(Redis::RedisKeys::BG_SHORYUKEN_QUEUES)

    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def run_migrations
    sidekiq_jobid = params[:lhm_migration] ? GlobalSidekiqWorker.enqueue(Scripts::RunLhmMigrations, params) : GlobalSidekiqWorker.enqueue(Scripts::RunHeavyMigrations, params)
    respond_to do |format|
      format.json do
        render json: {sidekiq_jobid: sidekiq_jobid}
      end
    end
  end

  def list_migration_jid
    queue, class_name = params[:lhm_migration] ? [SidekiqMigrationQueue::LHM_MIG_QUEUE, SidekiqMigrationQueue::RUN_LHM_MIGRATION_CLASS] : [SidekiqMigrationQueue::ADHOC_MIG_QUEUE, SidekiqMigrationQueue::RUN_HEAVY_MIGRATION_CLASS]
    job_list = []
    Sidekiq::Workers.new.each do |_process_id, _thread_id, work|
      if work["queue"] == queue && work["payload"]["class"] == class_name && work["payload"]["args"].first["code_id"] == params[:code_id]
        migration_run_id = work["payload"]["args"].first["id"]
        jid = work["payload"]["jid"]
        key_hash = {}
        key_hash[migration_run_id] = jid
        job_list << key_hash
      end
    end
    respond_to do |format|
      format.json do
        render json: job_list
      end
    end
  end

  def kill_migrations
    GlobalSidekiqWorker.enqueue(Scripts::StopMigrations, params)
    respond_to do |format|
      format.json do
        render json: {status: "success"}
      end
    end
  end

  def test_bed_exporter
    uniq_job_id = SecureRandom.hex
    Rails.logger.info("[TestBed] uniq_job_id: #{uniq_job_id}")
    GlobalSidekiqWorker.enqueue(Workers::TestBedExportWorker, {
      account_ids: params[:account_ids],
      uniq_job_id: uniq_job_id,
      import_api_info: JSON.parse(params[:import_api_info].to_json)
    })

    respond_to do |format|
      format.json do
        render json: {status: "success", uniq_job_id: uniq_job_id}
      end
    end
  end

  def test_bed_importer
    GlobalSidekiqWorker.enqueue(Workers::TestBedImportWorker, {
      test_bed_export_info: JSON.parse(params[:test_bed_export_info].to_json),
      uniq_job_id: params[:uniq_job_id]
    })

    head :ok
  end

  def test_bed_importer_account_status
    uniq_job_id = params[:uniq_job_id]
    source_account_id = params[:source_account_id]
    target_account_id = BaseRedis.get_full_hash("import_#{uniq_job_id}")&.dig(source_account_id.to_s)

    result = {}
    if target_account_id.blank?
      result[:status] = "pending"
    else
      Sharding.select_shard_of(target_account_id) do
        target_account = Account.fetch_by_id(target_account_id)
        config_set = target_account.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account])
        result[:status] = "completed"
        result[:co_records_import_status] = config_set.additional_data['co_records_import_status']
        result[:target_account_id] = target_account_id
        result[:target_domain] = Account.fetch_by_id(target_account_id).full_domain
      end
    end

    render json: result
  end

  def get_lhm_migration_stats
    result = {}
    begin
      model_name = params[:model_name].constantize
      total_column_count, total_row_size = get_table_stats(model_name)
      trigger_present = get_trigger_present(model_name.table_name)
      result[:status] = "success"
      result[:total_column_count] = total_column_count
      result[:total_row_size] = total_row_size
      result[:trigger_present] = trigger_present
      result[:table_name] = model_name.table_name
    rescue => e
      result[:status] = "failed"
      result[:message] = "#{e.class} - #{e.message}"
    ensure
      respond_to do |format|
        format.json do
          render json: result
        end
      end
    end
  end

  def update_sidekiq_block_queue
    result = {}
    blocklisted_queue = params['queue'].split(",")
    if params[:action_type].eql?("add")
      blocklisted_queue.each do |queue|
        BaseRedis.sadd(Redis::RedisKeys::BG_BLOCKLIST_QUEUES, queue)
      end
      result[:msg] = "This queue is added to the global blocklist"
    else
      blocklisted_queue.each do |queue|
        BaseRedis.srem(Redis::RedisKeys::BG_BLOCKLIST_QUEUES, queue)
      end
      result[:msg] = "This queue is removed from the global blocklist"
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end

  end

  def fluffy_api_rules
    api_instance = Fluffy::RulesApi.new
    opts = {
      product: 'FRESHSERVICE'
    }
    result = api_instance.get_all_rules(opts)

    respond_to do |format|
      format.json do
        render json: {rules: result.to_json}
      end
    end
  end

  def update_fluffy_api_rules
    new_rules = JSON.parse(params[:new_rules])
    rules_to_update = []

    new_rules.each do |rule_json|
      rule_json.deep_symbolize_keys!
      url_matchers = []
      rule_json[:urlMatcher].each do |url_matcher_json|
        url_matcher = Fluffy::Matcher.new(verb_type: url_matcher_json[:verb_type], value: url_matcher_json[:value])
        url_matchers << url_matcher
      end
      new_rule = Fluffy::Rule.new(
                  label: rule_json[:label],
                  limit: rule_json[:limit],
                  flags: rule_json[:flags],
                  granularity: rule_json[:granularity],
                  url_matcher: url_matchers)
      rules_to_update << new_rule
    end

    api_instance = Fluffy::RulesApi.new
    opts = {
      rule: rules_to_update
    }
    api_instance.create_rules(opts)
    render json: {status: "success"}
  end

  def update_account_whitelist_domains
    result = {}
    begin
      select_account do
        key = Redis::RedisKeys.key(:account_whitelisted_spam_domains, Account.current.id)
        domains = params[:domains].split(",")
        safe_send("#{params[:type]}_whitelist_account_domain", key, domains)
        result[:message] = "Whitelisted domain for account #{params["acc_id"]} has been updated successfully"
        result[:status] = "success"
      end
    rescue
      result[:message] = "Error while updating the account whitelisted domains"
      result[:status] = "error"
    end
    render json: result
  end

  def update_spam_domain
    result = {}
    begin
      if params[:type] == "exist"
        result[:message] = exist_spam_domain?(params[:sub_domain]) ? "Already Spammed" : "Domain is not in spam list"
        result[:status] = "success"
      else
        safe_send("#{params[:type]}_spam_domain", params[:sub_domain])
        result[:message] = "Spam-domain  has been updated successfully"
        result[:status] = "success"
      end
    rescue
      result[:message] = "Error while updating Spamdomain"
      result[:status] = "error"
    end
    render json: result
  end

  def validate_queue
    response = {}
    sidekiq_queues = Psych::load_file(Rails.root.join('config/sidekiq_client.yml'))[Rails.env].deep_symbolize_keys!
    response[:status] = sidekiq_queues[:queues].include?([params[:queue_name].to_s]) ? true : false
    render json: response
  end

  def adhoc_sidekiq_queues
    response = {}
    adhoc_sidekiq_queues = BaseRedis.get_full_hash(adhoc_redis_key(params[:color]))
    unless adhoc_sidekiq_queues.empty?
      response[:queues] = Psych.load(adhoc_sidekiq_queues['queues'])
      response[:concurrency] = adhoc_sidekiq_queues['concurrency'].to_i
      response[:replicas] = adhoc_sidekiq_queues['replicas'].to_i
    end
    render json: response
  end

  def update_adhoc_sidekiq_config
    response = {}
    if BaseRedis.save_full_hash_in_key(adhoc_redis_key(params[:color]),
                                       { queues: params[:queues],
                                         concurrency: params[:concurrency],
                                         replicas: params[:replicas]
                                       })
      response[:status] = "success"
      response[:message] = "Adhoc Sidekiq configuration has been updated successfully"
    else
      response[:status] = "error"
      response[:message] = "Error while updating Adhoc Sidekiq configuration"
    end
    render json: response
  end

  def delete_adhoc_sidekiq_config
    response = {}
    if BaseRedis.remove_key(adhoc_redis_key(params[:color]))
      response[:status] = "success"
      response[:message] = "Adhoc Sidekiq configuration deleted successfully"
    else
      response[:status] = "error"
      response[:message] = "Error while deleting Adhoc Sidekiq configuration"
    end
    render json: response
  end

  def initiate_populator
    response = {}
    begin
      GlobalSidekiqWorker.enqueue(DataPopulator::InitiatePopulator, params[:data_populator].to_h)
      response[:status] = "success"
    rescue => e
      Rails.logger.info("Error while initiating the data population, #{e.inspect}")
      response[:status] = "error"
      response[:message] = "Error in intiating the data population - #{e.inspect}"
    end
    render json: response
  end

  def remove_job_busy_set
    response = {}
    begin
      if params[:color] == SIDEKIQ_UI_CONFIG['other_colour_sidekiq']
        oc_client = other_color_sidekiq_client
        args = {}
        args['args'] = Array.wrap(params.to_h)
        args['class'] = RemoveBusySetJobWorker
        args['uuid'] = Thread.current[:message_uuid]
        args['enqueueing_class'] = 1
        oc_client.push(args)
      else
        GlobalSidekiqWorker.enqueue(RemoveBusySetJobWorker, params)
      end
      response[:status] = 'success'
    rescue => err
      Rails.logger.info("Error while enqueuing RemoveBusySetJobWorker, #{err.inspect}")
      response[:status] = 'error'
      response[:message] = "Error while enqueuing RemoveBusySetJobWorker - #{err.inspect}"
    end
    render json: response
  end

  def get_certificate
    begin
      fcm_response = Fcm::ApiWrapper.get_instance.get_certificate(params[:custom_domain])
      Rails.logger.info("Response from FCM: #{fcm_response}")
      respond_to do |format|
        format.json do
          render json: fcm_response
        end
      end
    rescue StandardError => e
      error_message = "Exception occurred: #{e.message}"
      Rails.logger.error(error_message)
      return render json: { error: error_message }
    end
  end

  def generate_cname
    begin
      fcm_response = Fcm::ApiWrapper.get_instance.create_cname_domain(params[:custom_domain], PodConfig['CURRENT_REGION'])
      Rails.logger.info("Response from FCM: #{fcm_response}")
      respond_to do |format|
        format.json do
          render json: fcm_response
        end
      end
    rescue StandardError => e
      error_message = "Exception occurred: #{e.message}"
      Rails.logger.error(error_message)
      return render json: { error: error_message }
    end
  end

  def create_certificate
    begin
      fcm_response = Fcm::ApiWrapper.get_instance.create_certificate(params[:custom_domain])
      Rails.logger.info("Response from FCM: #{fcm_response}")
      respond_to do |format|
        format.json do
          render json: fcm_response
        end
      end
    rescue StandardError => e
      error_message = "Exception occurred: #{e.message}"
      Rails.logger.error(error_message)
      return render json: { error: error_message }
    end
  end

  def delete_certificate
    begin
      fcm_response = Fcm::ApiWrapper.get_instance.delete_certificate(params[:custom_domain])
      Rails.logger.info("Response from FCM: #{fcm_response}")
      respond_to do |format|
        format.json do
          render json: fcm_response
        end
      end
    rescue StandardError => e
      error_message = "Exception occurred: #{e.message}"
      Rails.logger.error(error_message)
      return render json: { error: error_message }
    end
  end

  private

    # Checks if trigger present for the given table from information schema triggers table wuth table name
    def get_trigger_present(table_name)
      trigger_present = "false"
      Sharding.select_latest_shard do
        trigger_present = "true" if ActiveRecord::Base.connection.execute("select count(*) from information_schema.triggers where event_object_table='#{table_name}'").first.first > 0
      end
      trigger_present
    end

    # Gets the total row size and column count using the model name
    # We are not using information schema table since row size in that is caculated for blob/text columns in different way.
    def get_table_stats(model_name)
      total_column_count = model_name.columns.size || 0
      total_row_size = 0
      model_name.columns.each do |col|
        total_row_size += col.limit unless col.limit.nil?
      end
      return total_column_count, total_row_size
    end

    def select_account(&block)
      begin
        Sharding.admin_select_shard_of(params[:account_id]) do
          account = Account.fetch_by_id(params[:account_id])
          account.make_current
          yield
        end
      end
    end

    def add_whitelist_account_domain(key, domains)
      domains.each do |dmn|
        BaseRedis::SpamWatcher.sadd(key, dmn.strip)
      end
    end

    def remove_whitelist_account_domain(key, domains)
      domains.each do |dmn|
        BaseRedis::SpamWatcher.srem(key, dmn.strip)
      end
    end

    def add_spam_domain(domain)
      domain = domain.strip
      BaseRedis::SpamWatcher.rpush(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, domain)
      BaseRedis::SpamWatcher.sadd(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS, domain)
    end

    def exist_spam_domain?(domain)
      domain = domain.strip
      restricted_domains = BaseRedis::SpamWatcher.lrange(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS)
      is_restricted_domain = restricted_domains.any? { |dmn| domain.include?(dmn) }
      is_blocklisted_domain = BaseRedis::SpamWatcher.sismember?(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS, domain)
      is_restricted_domain && is_blocklisted_domain
    end

    def remove_keys_from_spam_domain?
      params[:signup_domain] = params[:signup_domain].strip
      $spam_watcher.lrem(Itil::RedisKeys::RESTRICTED_SIGNUP_DOMAINS, 0, params[:signup_domain]) > 0 &&
      $spam_watcher.srem(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS, params[:signup_domain])
    end

    def adhoc_redis_key(color)
      color.eql?('green') ? Redis::RedisKeys::ADHOC_SIDEKIQ_GREEN : Redis::RedisKeys::ADHOC_SIDEKIQ_BLUE
    end

    def other_color_sidekiq_client
      other_colour_config = SIDEKIQ_UI_CONFIG[SIDEKIQ_UI_CONFIG['other_colour_sidekiq']]
      other_colour_datastore = Redis.new(host: other_colour_config['host'], port: other_colour_config['port'], password: other_colour_config['password'])
      other_colour_conn = Redis::Namespace.new(SIDEKIQ_UI_CONFIG['other_colour_sidekiq'], redis: other_colour_datastore)
      other_colour_pool = ConnectionPool.new(size: 1, timeout: SIDEKIQ_CLIENT_CONFIG['timeout']) { other_colour_conn }
      Sidekiq::Client.new(other_colour_pool)
    end

    def render_error_message(error_message)
      Rails.logger.error(error_message)
      return render json: { error: error_message }
    end

    def find_account_and_user
      begin
        Sharding.select_shard_of(params[:account_id]) do
          Sharding.run_on_replica do
            @account = Account.find_by(id: params[:account_id])
            @account.make_current
            @user = Account.current.users.find_by(email: params[:email])
            return render_error_message("User not found with email: #{params[:email]}") if @user.nil?
            @user.make_current
          end
        end
      rescue ActiveRecord::RecordNotFound
        return render_error_message("Account not found with id: #{params[:account_id]}")
      rescue StandardError => e
        error_message = "Exception occurred: #{e.message}"
        return render_error_message(error_message)
      end
  end
end
