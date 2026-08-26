# frozen_string_literal: true
module PrimaryWorkspaceConcern
  extend ActiveSupport::Concern

  def check_privilege
    if action == :create && !params.key?(:workspace_id)
      primary_workspace_id = Workspace.primary_workspace_display_id
      params[:workspace_id] = primary_workspace_id
      key = if params.key?(resource)
        key = resource
      elsif params.key?(cname)
        key = cname
      end
      params[key][:workspace_id] = primary_workspace_id if key && params.dig(key, :workspace_id).nil?
    end
    super
  end
end
