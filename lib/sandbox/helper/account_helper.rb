module Sandbox::Helper::AccountHelper
  include Subscription::Currencies::Constants
  include Sandbox::Helper::DestroyHelper
  include FreshdeskCore::Model
  include FreshdeskCore::WorkspaceDestroy

  def create_sandbox_account args
    Account.reset_current_account
    User.reset_current
    signup = nil
    signup_params = get_signup_params(args[:prod_account],args[:user],args[:domain_name])
    signup_params.merge!(meta_signup_params(args[:prod_account]))
    Sharding.select_sandbox_shard do
      time_zone = signup_params.delete('time_zone')
      signup = Signup.new(signup_params)
      signup.instance_variable_set(:@time_zone, time_zone)
      signup.save!
    end
    args[:prod_account].make_current
    args[:user].make_current
    signup.account
  end

  def fetch_sandbox_account(id)
    Sharding.select_sandbox_shard do
      Account.fetch_by_id(id)
    end
  end

  def populate_sandbox_config(account, w_display_id, expiry_date, key)
    sandbox_config = Config.sandbox_config
    if sandbox_config&.config.present?
      config = sandbox_config.config
      config[key][:workspace_info][w_display_id] = {}
      config[key][:workspace_info][w_display_id][:expiry_date] = expiry_date
      sandbox_config.save
    else
      Config.sandbox_config = {
        key => {url: account.full_domain, id: account.id, version: 'v2', workspace_info: { w_display_id => {expiry_date: expiry_date} }}
      }
    end
  end

  def perform_single_workspace_destroy(sandbox_account_id, prod_account)
    prod_workspace = Workspace.current
    prod_usr = User.current
    begin
      Sharding.select_sandbox_shard do
        sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
        ActsAsTenant.current_tenant = sandbox_account
        sandbox_ws = sandbox_account.workspaces.find_by(display_id: prod_workspace.display_id)
        if sandbox_ws.present?
          sandbox_ws.make_current
          sb_user = sandbox_account.system_user_from_cache
          sb_user.make_current if sb_user.present?
          destroy_workspace
          clear_ws_sandbox_config(sandbox_ws.display_id, :prod)
          clear_users_cache(sandbox_ws)
          sandbox_ws.destroy! unless Thread.current[:sandbox_data_migration]
        end
      end
    ensure
      prod_account.make_current
      ActsAsTenant.current_tenant = prod_account
      prod_workspace.make_current
      prod_usr&.make_current
    end
    clear_configuration(prod_account.id, sandbox_account_id, true)
  end

  def can_destroy_sandbox?
    return true unless Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    return !any_other_active_sandbox_available?(Account.current, Account.current.sandbox_account_id)
  end

  def clear_users_cache(workspace)
    workspace.users.each do |user|
      user.clear_privileged_workspaces_cache
      user.clear_workspace_privileges_from_cache
    end
  end

  def other_ws_create_inprogress?
    create_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], status: SandboxJob::STATUSES[:in_progress], account_id: Account.current.id)
    data_mig_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:data_migration], status: SandboxJob::STATUSES[:in_progress], account_id: Account.current.id)
    return create_job.present? || data_mig_job.present?
  end

  def first_ws_create_inprogress?
    create_ws_ids = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:account_creation], status: SandboxJob::STATUSES[:in_progress], account_id: Account.current.id).pluck(:workspace_id).uniq
    create_ws_ids.present? && create_ws_ids.size == 1
  end

  def last_ws_destroy_inprogress?
    create_ws_ids = SandboxJob.where(job_type: [SandboxJob::JOB_TYPES[:account_creation], SandboxJob::JOB_TYPES[:data_migration]], status: SandboxJob::STATUSES[:completed], account_id: Account.current.id).pluck(:workspace_id).uniq
    create_ws_ids.delete(Workspace.current.display_id)
    destroy_job = SandboxJob.where(job_type: SandboxJob::JOB_TYPES[:destroy_sandbox], status: SandboxJob::STATUSES[:in_progress], account_id: Account.current.id).present?
    Account.current.sandbox_account_id.present? && create_ws_ids.size <= 1 && destroy_job.present?
  end

  def self.legacy_sandbox_creation_cutoff_date_utc(account_id)
    account_key = "LegacySandboxCreationCutoff_#{account_id}"
    BaseRedis.get_key(account_key) || '2024-11-05T00:00:00+00:00'
  end

  def self.legacy_sandbox_creation_allowed_for_datetime?(account_id, datetime = DateTime.now)
    creation_cutoff_date_string = Sandbox::Helper::AccountHelper.legacy_sandbox_creation_cutoff_date_utc(account_id)
    creation_cutoff_date = DateTime.parse(creation_cutoff_date_string)
    datetime.utc < creation_cutoff_date.utc
  end

  private
    # need to cleanup the agent created as part of signup, as it will create a conflict during
    # prod copy and create system user in sandbox account, as it will be skipped in fixtures for sandbox signup.
    def cleanup_sandbox(sandbox_account)
      Thread.current[:sandbox_signup] = true
      Sharding.select_shard_of(sandbox_account.id) do
        sandbox_account.make_current
        sandbox_account.users.each {|user| user.destroy}
        sandbox_account.features.delete_all # no callback needed for feature removal in sandbox.
        sandbox_account.roles.destroy_all # delete_all will just nullify account_id changing it to destroy_all
        sandbox_account.scoreboard_levels.destroy_all # delete scoreboard level copied as part of fixture
        create_system_user(sandbox_account)
      end
      Thread.current[:sandbox_signup] = nil
    end

    def create_system_user(sandbox_account)
      # since user_role_id is set_to nil as part of validation on on_create, we need to set it explicitly.
      user = sandbox_account.users.new({:name => User::USER_TYPE_NAME[:system_user],:email => sandbox_account.system_user_email })
      user.user_role = User::USER_TYPE_CODE[:system_user]
      user.save!
    end

    def get_signup_params(account, user, domain_name)
      params = {
        "user_email" => user.email,
        "user_name" => user.name,
        "account_name" => account.name + " (Sandbox)".freeze,
        "account_domain" => domain_name,
        "locale" => account.language, 
        "time_zone" => account.time_zone,
        "sandbox_account" => true,
        "ws_signup_params" => {}
      }
      if account.freshid_org_v2_enabled?
        params["org_domain"] = account.organisation.domain
      end
      params
    end

    def update_subscription(sandbox_account)
      Sharding.select_shard_of(sandbox_account.id) do
        sandbox_account.make_current
        subscription = sandbox_account.subscription
        subscription.set_billing_params(DEFAULT_CURRENCY)
        subscription.state = Subscription::TRIAL
        subscription.update_columns(subscription_currency_id: subscription.subscription_currency_id, state: subscription.state) # not updating next_renewal_at since account config additional_data will handle that
      end
    end

    def meta_signup_params(account)
      {
        "prod_account_id" => account.id
      }
    end
end
