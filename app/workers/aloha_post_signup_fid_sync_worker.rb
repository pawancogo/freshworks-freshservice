# frozen_string_literal: true

# Runs after Aloha signup HTTP success. Aloha signup skips FreshID extension sync during the
# signup request (`RequestStore[:aloha_signup]`); this worker replays those syncs once the org exists.
#
# Aloha signup skips FreshID extension sync on create for Account, AccountAdditionalSettings,
# alert-management Config (global workspace), and main Portal — replay those here once org exists.
class AlohaPostSignupFidSyncWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3

  LOCK_TTL = 5.minutes.to_i
  GROUP_SYNC_EMPTY_RETRIES = 3
  # Delay before each Sidekiq retry (all exception types for this worker).
  FID_ACCOUNT_LOOKUP_DELAY_SECONDS = 60

  sidekiq_retry_in { |_count, _exception| FID_ACCOUNT_LOOKUP_DELAY_SECONDS }

  SYNC_STEPS = %i[
    sync_default_roles_to_fid
    sync_users
    sync_agents
    sync_workspaces_create_at_fid
    sync_extension_creates_after_aloha_signup
    sync_portal
    sync_default_admin_user_role_to_fid
    sync_groups
    sync_agents_fid_product_group
  ].freeze

  def perform(_args = {})
    lock_key = Redis::RedisKeys::ALOHA_POST_SIGNUP_FID_SYNC_LOCK % { account_id: current_account.id }
    begin
      BaseRedis.with_lock(lock_key, LOCK_TTL) { run_sync_under_lock }
    rescue BaseRedis::LockAcquiredError
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") do
        Rails.logger.info('skip: another Aloha post-signup FID sync job is already running for this account')
      end
    end
  end

  private

  # Must not use `return` inside BaseRedis.with_lock's block (would skip lock release).
  def run_sync_under_lock
    ensure_freshid_account_exists!
    BaseRedis.remove_key(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: current_account.id })
    SYNC_STEPS.each { |step| with_exception_logging(step) { send(step) } }
  end

  def ensure_freshid_account_exists!
    org_domain = current_account.organisation.domain
    tag = "AlohaPostSignupFidSyncWorker : #{current_account.id}"
    response = Freshid::V2::Models::Account.find_by_domain(current_account.full_domain, org_domain)

    if fid_account_lookup_success?(response)
      Rails.logger.tagged(tag) { Rails.logger.info('FreshID account ready (lookup)') }
      return
    end

    Rails.logger.tagged(tag) do
      Rails.logger.info(
        "FreshID account not found yet for #{current_account.full_domain}; retry scheduled via Sidekiq " \
        "(#{FID_ACCOUNT_LOOKUP_DELAY_SECONDS}s delay before next attempt)"
      )
    end
    raise StandardError,
          "FreshID account not ready for #{current_account.full_domain} (Sidekiq will retry)"
  end

  def fid_account_lookup_success?(response)
    return true if response.try(&:id)
    false
  end

  def with_exception_logging(method_name)
    yield
  rescue StandardError => e
    log_tag = "AlohaPostSignupFidSyncWorker Exception : #{Account.current.id}"
    Rails.logger.tagged(log_tag) do
      Rails.logger.error(
        "exception in #{self.class.name}##{method_name}: #{e.class}: #{e.message}\n#{e.backtrace&.join("\n")}"
      )
    end
    raise
  end

  def current_account
    Account.current
  end

  def sync_groups
    tag = "AlohaPostSignupFidSyncWorker : #{current_account.id}"
    Rails.logger.tagged(tag) { Rails.logger.info "sync_groups start" }
    groups = current_account.groups
    Rails.logger.tagged(tag) { Rails.logger.info "sync_groups inspect #{groups.inspect}" }
    GROUP_SYNC_EMPTY_RETRIES.times do |n|
      break unless groups.empty?

      Rails.logger.tagged(tag) { Rails.logger.info "sync_groups: groups empty, retry #{n + 1}/#{GROUP_SYNC_EMPTY_RETRIES} after 5 seconds" }
      sleep(5)
      groups = current_account.groups.reload
      Rails.logger.tagged(tag) { Rails.logger.info "sync_groups after retry inspect #{groups.inspect}" }
    end
    groups.each do |group|
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_groups : #{current_account.id}") { Rails.logger.info "group #{group.inspect}" }
      Freshid::V2::Extensions::Group::GroupSyncService.new(group).sync_fid_product_group
    end
  end

  def sync_users
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") { Rails.logger.info 'sync_users start' }
    current_account.all_users.find_each do |user|
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker before Sync user: #{current_account.id}") { Rails.logger.info "#{user.inspect}" }
      next if user.deleted? || user.is_account_admin?
      user.create_freshid_v2_user
      user.save!
      user.sync_extensions_fid(:create) unless user.agent?
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker after Sync user: #{current_account.id}") { Rails.logger.info "#{user.inspect}" }
    end
  end

  def sync_agents
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") { Rails.logger.info 'sync_agents start' }
    current_account.all_agents.includes(:user).find_each do |agent|
      user = agent.user
      next if user.blank? || user.deleted?
      next unless user.freshid_user_id.blank?
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") { Rails.logger.info "sync_agents agent= #{agent.inspect}" }
      agent.save!
      agent.sync_extensions_fid(:create)
    end
  end

  # Agent#sync_fid_product_group is skipped on save during Aloha signup; replay it after FID users exist.
  def sync_agents_fid_product_group
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") { Rails.logger.info 'sync_agents_fid_product_group start' }
    current_account.all_agents.includes(:user).find_each do |agent|
      user = agent.user
      next if user.blank? || user.deleted? || user.freshid_user_id.blank?
      next unless agent.product_group_sync_enabled?
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker agentgroup: #{current_account.id}") { Rails.logger.info "Product group agent= #{agent.inspect}" }
      agent.sync_fid_product_group
    end
  end

  def sync_extension_creates_after_aloha_signup
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") {  Rails.logger.info 'sync_extension_creates_after_aloha_signup start' }
    current_account.sync_extensions_fid(:create)
    current_account.account_additional_settings.sync_extensions_fid(:create)

    global_ws = Workspace.global_workspace
    if global_ws.present?
      alert_cfg = Config.find_by(
        account_id: current_account.id,
        config_type: Config::TYPES[:alert_management],
        workspace_id: global_ws.display_id
      )
      alert_cfg&.sync_extensions_fid(:create)
    end

    current_account.main_portal.sync_extensions_fid(:create)
  end

  def sync_workspaces_create_at_fid
    tag = "AlohaPostSignupFidSyncWorker : #{current_account.id}"
    Rails.logger.tagged(tag) { Rails.logger.info('[sync_workspaces_create_at_fid] stage=start') }
    current_account.workspaces_from_db.find_each do |workspace|
      ws_ctx = "workspace_id=#{workspace.id} workspace_display_id=#{workspace.display_id}"
      Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=workspace_iteration_begin #{ws_ctx}") }
      workspace.create_or_update_workspace_at_fid
      Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=after_create_or_update_workspace_at_fid #{ws_ctx}") }
      if current_account.itsm_change_risk_mgmt? && workspace.non_global_it_like_template?
        workspace.safe_send(:set_default_change_risk_threshold)
        Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=after_set_default_change_risk_threshold #{ws_ctx}") }
      end
      workspace.save!
      Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=after_save_workspace #{ws_ctx}") }
      workspace.workspace_users.find_each do |wsu|
        wsu_ctx = "#{ws_ctx} workspace_user_id=#{wsu.id}"
        Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=before_map_user_to_workspace_in_freshid #{wsu_ctx}") }
        wsu.send(:map_user_to_workspace_in_freshid)
        Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=after_map_user_to_workspace_in_freshid #{wsu_ctx}") }
      end
      Rails.logger.tagged(tag) { Rails.logger.info("[sync_workspaces_create_at_fid] stage=workspace_iteration_complete #{ws_ctx}") }
    end
    Rails.logger.tagged(tag) { Rails.logger.info('[sync_workspaces_create_at_fid] stage=all_workspaces_complete') }
  end

  def sync_portal
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info 'start sync_portal' }
    current_account.main_portal.check_and_update_more_sso_configured
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info "#{current_account.esm_multiple_portals_itsm?} - #{current_account.itsm?}" }
    current_account.main_portal.sync_main_portal_to_fid
    if current_account.msp?
      current_account.main_portal_from_cache.add_msp_client_mapping
      current_account.main_portal.clear_portal_specific_cache(current_account.main_portal, current_account)
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info 'MSP Start sync_portal' }
      msp_client = current_account.clients.where(display_id: Client::MSP_CLIENT_DISPLAY_ID).first
      org_admin = (User.current&.email == current_account.admin_email) ? User.current : current_account.users.find_by(email: current_account.admin_email)
      response = org_admin.workspace_users.create!(workspace_id: msp_client.display_id)
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info "response : #{response.inspect}" }
      org_admin.map_workspace_to_freshid(msp_client.id) unless current_account.er_rbac_platform_integration?
      portal = current_account.main_portal
      portal.map_product_workspace_ids = portal.get_client_ids_from_display_ids([Client::MSP_CLIENT_DISPLAY_ID])
      portal_response = portal.freshid_portal_api('update_workspace_mapping')
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info "value : #{portal_response.inspect}" }
    end
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_portal : #{current_account.id}") { Rails.logger.info 'End sync_portal' }
  end

  def sync_default_admin_user_role_to_fid
    begin
      Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_admin_user_role_to_fid : #{current_account.id}") { Rails.logger.info 'Start' }
      if current_account.er_rbac_platform_integration?
        Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_admin_user_role_to_fid : #{current_account.id}") { Rails.logger.info "user: #{current_user.inspect}" }
        response = current_user.agent.sync_extensions_fid(:create)
        Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_admin_user_role_to_fid : #{current_account.id}") { Rails.logger.info "Response: #{response.inspect}" }
        role_mapping_response = current_user.user_roles.each(&:create_freshid_user_role_mapping)
        Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_admin_user_role_to_fid : #{current_account.id}") { Rails.logger.info "role_mapping_response: #{role_mapping_response.inspect}" }
        ws_response = WorkspacePrivilege.sync_workspace_mappings_for_user(current_user)
        Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_admin_user_role_to_fid : #{current_account.id}") { Rails.logger.info "ws_response: #{ws_response.inspect}" }
      end
    rescue => e
      Rails.logger.error("Error occurred while syncing default admin user role to FID, Acc ID: #{current_account.id}, Msg: #{e.message}")
    end
  end

  def current_user
    current_account.users.find_by(email: current_account.admin_email)
  end

  def sync_default_roles_to_fid
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker : #{current_account.id}") { Rails.logger.info 'sync_default_roles_to_fid start' }
    return unless current_account.er_rbac_platform_integration?
    current_account.roles.each(&:create_freshid_role)
    Rails.logger.tagged("AlohaPostSignupFidSyncWorker sync_default_roles_to_fid: #{current_account.id}") { Rails.logger.info 'sync_default_roles_to_fid End' }
  end
end
