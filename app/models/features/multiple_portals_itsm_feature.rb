# frozen_string_literal: true

class MultiplePortalsItsmFeature < Features::Feature
  after_destroy :cleanup_portals, unless: -> { account.msp_enabled? }

  private

  def cleanup_portals
    return if account.portals.count <= 1

    main_portal = account.main_portal_from_cache
    return unless main_portal

    map_default_portal_to_all_workspaces(main_portal)
    reset_user_portal_mappings(main_portal)
    SidekiqWorker.enqueue(Portal::MultiplePortalsItsmCleanupWorker, {})
  rescue => e
    log_error('cleanup failed', e)
  end

  def map_default_portal_to_all_workspaces(main_portal)
    portal_setting_type_id = WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]

    main_portal_settings = WorkspaceSharedSetting.where(
      account_id: account.id,
      setting_type_id: portal_setting_type_id,
      setting_id: main_portal.id
    )

    first_setting = main_portal_settings.first
    if first_setting
      first_setting.update!(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      main_portal_settings.where.not(id: first_setting.id).delete_all
    else
      WorkspaceSharedSetting.create!(
        account_id: account.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        setting_type_id: portal_setting_type_id,
        setting_id: main_portal.id
      )
    end
  rescue => e
    log_error('error mapping default portal to all workspaces', e)
  end

  def reset_user_portal_mappings(main_portal)
    login_config = main_portal&.login_config

    login_config.update!(login_type: Portal::LoginConfig::LOGIN_TYPES[:all], login_configs: {}) if login_config&.login_type_specific?
  rescue => e
    log_error('error resetting user portal mappings', e)
  end

  def log_error(context, exception)
    Rails.logger.error("MultiplePortalsItsmFeature #{context} for account #{account.id}: #{exception.message}\n#{exception.backtrace.join("\n")}")
  end
end
