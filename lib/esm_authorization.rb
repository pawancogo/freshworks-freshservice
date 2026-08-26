# frozen_string_literal: true
module EsmAuthorization
  private

  def esm_allowed?
    return false unless ABILITIES.key?(resource)
    fetch_privileges.each do |privilege|
      if [:all, action].include? privilege.action
        workspace = Workspace.current
        permissible_workspace_ids = current_user.user_workspaces(privilege.name).collect(&:display_id)
        # For global admin if user has the admin access in global workspace privelege he will be given access to all workspaces
        # But for restricted workspaces we need to restrict global admin as well. so checked !workspace.restricted
        if (WorkspaceStrategies::Helpers::User.fetch('account_level_privileges', current_user.customer?).include?(privilege.name.to_s) || privilege.account_level_access) && !workspace&.restricted
          next unless permissible_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          return true
        end
        return true if permissible(workspace&.display_id, permissible_workspace_ids)
      end
    end
    false
  end

  def permissible(workspace_id, permissible_workspace_ids)
    global_workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    if request.get? && (action == :edit || action == :show)
      # if object belongs to global_workspace, all agents can view it
      # if object belongs to specific workspace, then the agents belonging to that workspace can view it
      return true if (workspace_id == global_workspace_id) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
    else
      # if object belongs to global_workspace, only global agents can update it
      # if object belongs to specific workspace then, the agents belonging to that workspace can update it
      return true if permissible_workspace_ids.include?(workspace_id)
    end
  end

  def fetch_privileges
    return ABILITIES[resource] unless User.current.business_team_addon_agent?
    ABILITIES[resource].select(&:business_agent)
  end
end
