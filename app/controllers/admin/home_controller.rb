class Admin::HomeController < Admin::AdminController
  verify_workspace_access! mod: :admin

  def index
  end
  def settings
    render template: "/admin/home/index"
  end

  private

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:index].include?(action)
    return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    permissible_workspace_ids.include?(workspace_id)
  end

  def set_selected_tab
    @selected_tab = view_admin_privilege ? :admin : :settings
  end

  def view_admin_privilege
    User.current.user_workspaces(:view_admin).present?
  end

  def collect_workspace_id
    workspace = super
    return workspace if workspace.present?
    workspaces = current_user.user_workspaces(:view_admin).presence || current_user.user_workspaces(:manage_tickets)
    return WorkspaceStrategies::Helpers::Workspace.fetch('fetch_default_workspace', workspaces)&.display_id if workspaces.present?
    WorkspaceStrategies::Helpers::Workspace.fetch('default_admin_workspace')
  end
end
