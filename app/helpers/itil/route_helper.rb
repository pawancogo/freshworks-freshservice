# frozen_string_literal:true
module Itil::RouteHelper
  # to fetch path using ruby's polymorphic_path method.
  def resource_locator(module_name, action, **options)
    array_path = [module_name]
    options[:workspace_id] = route_workspace_id(options)
    array_path.insert(0, 'workspaces')
    array_path.insert(0, action) unless action.eql?(:index)
    return "#{array_path.join('_')}_path" if options.delete(:return_path)
    polymorphic_path(array_path.join('_').to_sym, options)
  end

  # to fetch existing URL in workspace namespace.
  def url_generator(existing_url, **options)
    workspace_id = route_workspace_id(options)

    return existing_url if workspace_id.blank?

    if options[:react_route]
      "/b/ws/#{workspace_id}#{existing_url}"
    else
      "/ws/#{workspace_id}#{existing_url}"
    end
  end

  private

  def route_workspace_id(options)
    return Workspace.primary_workspace_display_id if Workspace.single_workspace_mode
    user_workspaces = User.current.user_workspaces(:view_admin)
    options[:workspace_id] || Workspace.current&.display_id || workspace_cookie(user_workspaces.map(&:display_id)) || user_workspace(user_workspaces)
  end

  # We need this method set_current_workspace is added only in admin_controller
  # If user comes from dashboard page or load any ticket or other transaction module url we load the left nav bar
  # Where the admin icon is generated using the current workspace where in that case there will be no workspace.current hence loaded user_workspace
  # ESM TODO: after handling admin redirection this might not be needed
  def user_workspace(workspaces)
    workspace = workspaces.detect { |ws| ws.display_id.eql?(cookies['current_workspace_id'].presence&.to_i) }
    workspace ||= WorkspaceStrategies::Helpers::Workspace.fetch('fetch_default_workspace', workspaces)&.make_current
    return if workspace.nil?
    cookies['current_workspace_id'] = { value: workspace.display_id, http_only: true }
    workspace.display_id
  end

  def workspace_cookie(user_workspaces)
    cookies['current_workspace_id'].to_i if user_workspaces.include?(cookies['current_workspace_id']&.to_i)
  end
end
