# frozen_string_literal: true

# Utility methods for portal management (query helpers, params handling, and whitelisted IP)
# rubocop:disable Style/ClassAndModuleChildren
module Portal::PortalsControllerMethods
  private

  # Query and helper methods
  # Check if multiple portals feature is enabled using strategy pattern
  def multiple_portals_flag_enabled?
    WorkspaceStrategies::Helpers::Portal.fetch('multiple_portals_flag_enabled', current_account)
  end

  def visible_workspace_ids
    @_visible_workspace_ids ||= begin
      current_account.workspaces_from_cache.visible.pluck(:display_id)
    end
  end

  def sync_virtual_agent_portal_config(params_hash = {})
    return portal.va_testing_config unless va_controlled_rollout_permitted? && params_hash.dig(:configs, :virtual_agent).present?
    FreddyConfigs.update_configs({ virtual_agent_portal: validated_va_portal_params(params_hash)[:enabled] }) if portal.main_portal? && account_has_single_portal?
    build_va_testing_config(params_hash)
  end

  def build_va_testing_config(params_hash = {})
    ServiceBot::VaTestingConfig.new(:support_portal, portal.va_testing_config, validated_va_portal_params(params_hash)).call
  end

  def validated_va_portal_params(params_hash = {})
    Portal::VaPortalConfigHelper.new(params_hash.dig(:configs, :virtual_agent), portal.va_testing_config).as_json
  end

  # Whitelisted IP handling methods
  # Transforms whitelisted_ip params and loads IP info for validation
  def handle_whitelisted_ip(portal_obj)
    return unless current_account.features_included?(:whitelisted_ips)
    return if portal_params[:whitelisted_ip].blank?

    whitelisted_ip_attributes = portal_params[:whitelisted_ip].dup
    whitelisted_ip_attributes[:ip_ranges] = normalize_ip_ranges(whitelisted_ip_attributes[:ip_ranges])
    if whitelisted_ip_attributes[:enabled].to_s.to_bool
      portal_obj.whitelisted_ip_attributes = ParamsHelper.mark_unsafe(params: whitelisted_ip_attributes)
      portal_obj.whitelisted_ip.load_ip_info(request.env['CLIENT_IP'])
    elsif portal_obj.whitelisted_ip.present?
      portal_obj.whitelisted_ip.enabled = whitelisted_ip_attributes[:enabled]
    end
  end

  def normalize_ip_ranges(ip_ranges)
    return [] if ip_ranges.blank?

    ranges = ip_ranges.is_a?(Array) ? ip_ranges : [ip_ranges]
    ranges.map do |range|
      {
        'start_ip' => range[:start_ip] || range['start_ip'],
        'end_ip' => range[:end_ip] || range['end_ip']
      }
    end.reject { |r| r['start_ip'].blank? || r['end_ip'].blank? }
  end

  def determine_workspace_mapping(workspace_ids)
    return workspace_ids unless Account.current.multiple_portals_itsm_enabled?

    # Rule 0: Handle mapped_workspaces conversion: "all_workspaces" → [1] (GLOBAL_WORKSPACE_DISPLAY_ID)
    return [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID] if portal_params[:mapped_workspaces] == Portal::Constants::MAPPED_WORKSPACES_ALL

    # Rule 2: If no workspaces provided (empty array or nil), default to all workspaces (for new portal creation)
    return [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID] if workspace_ids.blank? && portal_params[:mapped_workspaces] == Portal::Constants::MAPPED_WORKSPACES_SPECIFIC

    workspace_ids
  end
end
# rubocop:enable Style/ClassAndModuleChildren
