class Account::CloneWorker < BaseWorker

  include Account::CloneImporter
  include Sandbox::HelperMethods
  include Sandbox::TableInfo

  sidekiq_options queue: :account_clone

  def perform args
    begin
      Thread.current[:account_clone] = true
      source_domain = args[:source_domain]
      notify_to = args[:notify_to]
      agent_email = args[:agent_email] || notify_to

      if detached_clone_im_flow?(args[:destination_pod], source_domain)
        instance_management_clone(source_domain, notify_to, agent_email, args)
      else
        old_sandbox_clone(source_domain, notify_to, agent_email, args)
      end
    rescue => e
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        Rails.logger.error("Account clone failed with error #{error_msg}")
        set_shard_status_not_found
        SandboxNotifier.send_with_sidekiq(:send_mail, { subject: "Account clone failure", link: source_domain,
                                                        to_email: notify_to, from_email: Freshservice::Support.email, type: CLONE_FAILURE})
    ensure
      Thread.current[:account_clone] = nil
      Thread.current[:synergy_signup] = nil
      Thread.current[:clone_source_acc_id] = nil
      Thread.current[:clone_account] = nil
      Thread.current[:cloned_account_id] = nil
      Account.reset_current
      ActsAsTenant.current_tenant = nil
    end
  end

  private

  def detached_clone_im_flow?(destination_pod, source_domain)
    @detached_clone_im_flow ||= if cross_pod_clone?(destination_pod)
        cross_pod_detached_clone_enabled?(source_domain)
    else
        same_pod_detached_clone_enabled?
    end
  end

  def cross_pod_detached_clone_enabled?(source_domain)
    redis_value = BaseRedis.get_key(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW)
    return true if redis_value == 'true'
    return false if redis_value.blank?

    check_account_in_redis_array(redis_value, source_domain)
  end

  def check_account_in_redis_array(redis_value, source_domain)
    parsed_value = JSON.parse(redis_value)
    return false unless parsed_value.is_a?(Array)

    acc_id = ShardMapping.lookup_with_domain(source_domain)&.account_id
    parsed_value.include?(acc_id)
  rescue JSON::ParserError => e
    Rails.logger.info "Error while parsing JSON, #{e.inspect}"
    false
  end

  def same_pod_detached_clone_enabled?
    BaseRedis.get_key(Redis::RedisKeys::DETACHED_CLONE_SAME_POD_IM_FLOW).present?
  end

  def instance_management_clone(source_domain, notify_to, agent_email, args)
    source_account = nil
    source_account_id = nil
    meta = nil
    Sharding.select_shard_of(source_domain) do
      source_account = Account.find_by(full_domain: source_domain)
      ActsAsTenant.current_tenant = source_account.make_current
      source_account_id = source_account.id
      meta = { alert_custom_field: source_account.itom_alert_custom_fields? }
    end
    return unless validate_domain?(source_account, notify_to, args[:target_domain])

    Rails.logger.info("IM flow: Cloning is started for account #{source_account_id}")

    Thread.current[:clone_account] = Account.current.id

    different_dest_pod = cross_pod_clone?(args[:destination_pod])
    target_domain = args[:target_domain]

    if different_dest_pod
      request_params = {
        notify_to: notify_to,
        agent_email: agent_email,
        source_domain: source_domain,
        source_region: PodConfig["CURRENT_REGION"],
        target_region: args[:destination_pod],
        target_method: :trigger_cross_pod_clone_worker,
        source_account_id: source_account_id,
        source_account_meta: meta
      }

      InstanceManagement::Core::DetachedAccountCloner.new.clone({ account_id: source_account_id, different_dest_pod: different_dest_pod, agent_email: agent_email, request_params: request_params , target_domain: target_domain })
    else
      InstanceManagement::Core::DetachedAccountCloner.new.clone({ account_id: source_account_id, different_dest_pod: different_dest_pod, agent_email: agent_email, target_domain: target_domain })
    end
  end

  def old_sandbox_clone(source_domain, notify_to, agent_email, args)
    options = {}
    source_account = nil
    source_account_id = nil
    Sharding.select_shard_of(source_domain) do
      source_account = Account.find_by(full_domain: source_domain)
      ActsAsTenant.current_tenant = source_account.make_current
      source_account_id = source_account.id
      Thread.current[:clone_source_acc_id] = source_account.id
    end

    @clone_started = false
    return unless validate_domain?(source_account, notify_to, args[:target_domain])

    @clone_started = true
    Rails.logger.info("Sandbox flow: Cloning is started for account #{source_account_id}")
    @job_type = SandboxJob::JOB_TYPES[:data_migration]
    repo_path = get_sb_path(source_account_id)
    empty_directory(repo_path)

    git_client = initialize_gitclient(repo_path)

    dest_branch = get_branch("#{source_account_id}_clone")
    git_client.create_branch(dest_branch)
    write_to_file("temp", "", repo_path)
    git_client.commit_files(dest_branch, { diff: true })

    source_branch = get_branch(source_account_id)
    git_client.create_branch(source_branch)
    Thread.current[:clone_account] = Account.current.id
    options[:prod_flag_config_lists] = Sandbox::Constants::FLAG_CONFIGS.select { |flag_config| flag_config if Account.current.safe_send("#{flag_config}?") }
    dump_data_to_file(source_account_id)
    commit_args = { diff: true }
    git_client.commit_files(source_branch, commit_args)
    different_dest_pod = args[:destination_pod].present? && !PodConfig["CURRENT_REGION"].eql?(args[:destination_pod])
    signup_params = sign_up_params(source_account, different_dest_pod)
    options[:source_account_id] = source_account_id

    diff = git_client.get_differences(dest_branch, source_branch)
    diff_hash = get_diff_hash(diff, git_client)

    if different_dest_pod
      content_path = "#{SandboxConfig[Rails.env]["dump_folder"]}/#{source_account_id}/account_clone_#{source_account_id}.yml"
      CloudAdapter::Storage.store(content_path, diff_hash.to_yaml, S3_CONFIG[:common_us_bucket], {region: PodConfig["GLOBAL_REGION"]}) # Need to store this commonly in US bucket
      options.delete(:prod_flag_config_lists) if options[:prod_flag_config_lists].blank? # Deleting it if empty to avoid mismatch in digest

      request_params = {
        signup_params: signup_params,
        options: options,
        s3_path: content_path,
        notify_to: notify_to,
        agent_email: agent_email,
        source_domain: source_domain,
        parent_account_support_v2_enabled: args[:parent_account_support_v2_enabled],
        parent_freshid_v2_enabled: args[:parent_freshid_v2_enabled],
        source_region: PodConfig["CURRENT_REGION"],
        target_method: :trigger_cross_pod_clone_worker
      }
      # Connect respective regional pod
      Fdadmin::ApiCalls.connect_regional_pod(request_params, args[:destination_pod], :post, PodConfig['pod_paths']['pod_endpoint'])
    else
      import_clone_diff(signup_params, diff_hash, notify_to, agent_email, options, args[:parent_account_support_v2_enabled])
    end
  ensure
    if @clone_started
      delete_git_branch(source_account_id, "#{source_account_id}_clone", false)
      remove_directory(repo_path)
    end
  end

  def initialize_gitclient(repo_path)
    return Sandbox::WorkspaceGitClient.new(repo_path)
  end

  def validate_domain?(account, notify_to, target_domain)
    target_domain ||= 'fs-test'
    new_domain = "#{account.domain}-#{target_domain}.#{AppConfig['base_domain'][Rails.env]}"
    valid_domain = DomainGenerator.valid_domain?(new_domain)
    unless valid_domain
      Rails.logger.error("Account clone failed since domain in already occupied")
      SandboxNotifier.send_with_sidekiq(:send_mail, { subject: "Account clone failure", link: new_domain,
                                                      to_email: notify_to, from_email: Freshservice::Support.email, type: CLONE_DUP_DOMAIN})
    end
    valid_domain
  end

  def cross_pod_clone?(destination_pod)
    destination_pod.present? && !PodConfig["CURRENT_REGION"].eql?(destination_pod)
  end

  def sign_up_params(account, new_org = false)
    Sharding.select_shard_of(account.id) do
      user = account.users.detect{|user| user.privilege?(:manage_account)}
      params = {
      "user_email" => user.email,
      "user_name" => user.name,
      "account_name" => "#{account.name} (Test)",
      "account_domain" => "#{account.domain}-fs-test",
      "locale" => account.language,
      "time_zone" => account.time_zone,
      "ws_signup_params" => true,
      "account_mode" => account.mode
      }
      # This is required for new gen PM approach
      params["synergy_signup"] = true if account.features_included?(:fr_project) || (!account.freshid_org_v2_enabled? && account.subscription.fr_project_plan?)
      params["org_domain"] = account.organisation.domain if account.freshid_org_v2_enabled? && !new_org
      params
    end
  end
end
