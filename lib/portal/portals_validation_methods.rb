# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren
module Portal::PortalsValidationMethods
  private

  def validate_access_permission
    return true if WorkspaceStrategies::Helpers::Workspace.fetch('can_manage_workspace?') && !current_account.msp_enabled? && current_account.esm_multiple_portals_itsm?
    render_request_error(:access_denied, 403)
  end
  def validate_main_portal_deletion
    return unless portal.main_portal?
    portal.errors.add(:portal, I18n.t('flash.portal.destroy.default_portal'))
  end

  def validate_main_portal_configured_for_single_portal
    return unless current_account.total_portals == 2
    main_portal = current_account.main_portal
    unless main_portal.global_workspace_mapped?
      portal.errors.add(
        :portal,
        I18n.t('flash.portal.destroy.main_portal_all_workspaces_required')
      )
    end
    unless main_portal.login_config&.login_type_all?
      portal.errors.add(
        :portal,
        I18n.t('flash.portal.destroy.main_portal_login_config_all_required')
      )
    end

    render_custom_errors(portal) if portal.errors.any?
  end
  def validate_no_orphan_workspaces
    return unless portal.workspace_shared_settings.exists?
    return if other_portal_maps_global_workspace?
    check_portal_less_workspaces(affected_workspace_ids_by_portal_change)
    render_custom_errors(portal) if portal.errors.any?
  end

  def affected_workspace_ids_by_portal_change
    return [] if action_name.to_sym == :update && portal_params[:mapped_workspaces] == Portal::Constants::MAPPED_WORKSPACES_ALL
    current_ids = portal.workspaces.pluck(:display_id).map(&:to_i)
    current_ids = current_ids.include?(Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID) ? visible_workspace_ids : current_ids
    return current_ids if action == :destroy
    current_ids - portal_params[:workspace_display_ids]
  end

  def other_portal_maps_global_workspace?
    WorkspaceSharedSetting.where(setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], workspace_id: Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID).where.not(setting_id: portal.id).exists?
  end

  def check_portal_less_workspaces(unmapped_workspace_ids)
    return if unmapped_workspace_ids.empty?
    covered_workspace_ids = WorkspaceSharedSetting.where(setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], workspace_id: unmapped_workspace_ids).where.not(setting_id: portal.id).pluck(:workspace_id).uniq
    portal_less_workspace_ids = unmapped_workspace_ids - covered_workspace_ids
    return if portal_less_workspace_ids.empty?
    portal_less_workspace_names = current_account.workspaces_from_cache_by_display_ids.values_at(*portal_less_workspace_ids.map(&:to_i)).compact.map(&:name)
    i18n_key = (action_name.to_sym == :update) ? 'flash.portal.update.workspace_portal_less' : 'flash.portal.destroy.workspace_portal_less'
    portal.errors.add(:portal, I18n.t(i18n_key, workspaces: portal_less_workspace_names.join(', ')))
  end

  def validate_single_portal_has_all_workspaces
    return unless account_has_single_portal?
    return if portal_params[:mapped_workspaces] == Portal::Constants::MAPPED_WORKSPACES_ALL
    portal.errors.add(:portal, I18n.t('flash.portal.create.single_portal_all_workspaces'))
  end

  def validate_portal_limit
    return unless portal_limit_reached?
    portal_for_limit_error.errors.add(:portal, I18n.t('flash.portal.create.portal_limit_reached', count: portal_creation_limit))
    render_custom_errors(portal_for_limit_error)
  end

  def portal_for_limit_error
    (action_name.to_sym == :clone) ? portal : new_portal
  end

  def portal_limit_reached?
    current_account.portals.count >= portal_creation_limit
  end

  def portal_creation_limit
    if current_account.subscription_from_cache.trial?
      Portal::Constants::TRIAL_ACCOUNT_MAX_PORTALS
    else
      current_account.max_workspaces_limit
    end
  end
end
# rubocop:enable Style/ClassAndModuleChildren
