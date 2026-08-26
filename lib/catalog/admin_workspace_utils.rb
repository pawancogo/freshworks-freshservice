# frozen_string_literal: true
module Catalog::AdminWorkspaceUtils
  extend ActiveSupport::Concern

  included do
    helper_method :current_workspace
  end

  private

  def set_current_workspace
    super
    # Ensure the current workspace is set to the one that is visible for the module type
    # For service_catalog, in ITSM its local and in MSP its global
    # If this module is accessed in expected context, it will set the workspace accordingly, else it will reset to nil
    # This is to ensure that the workspace is always set correctly based on the module type
    # If workspace reset to nil, in application_concern - check_user_workspace method will return access_denied to ensure visibility

    # Return early if module is valid, workspace current is present and workspace is visible for this module type
    return if mod.present? && Workspace.current && workspace_visible_for_module?

    # Reset workspace if module is nil or workspace.current is nil ornot visible in current workspace
    Workspace.reset_current
    @current_workspace = nil
  end

  def current_workspace
    Workspace.current
  end

  def workspace_visible_for_module?
    WorkspaceStrategies::Visible.new(
      module_type: mod,
      workspace: Workspace.current
    ).call
  end
end
