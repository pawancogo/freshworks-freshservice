# frozen_string_literal: true
module Workspace::ApiHelper
  private

  def validatable_workspace_id
    return (params[:workspace_id] || params.dig(cname, :workspace_id)) if private_api?
    # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
    params[:workspace_id] = nil if [Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s].include?(params[:workspace_id].to_s)
    params[:workspace_id]
  end
end
