# frozen_string_literal: true

module PortalSelector
  extend self

  Result = Struct.new(:portal, :skip_email, :error, keyword_init: true)

  STRATEGIES = %i[current_only current workspace].freeze

  def call(user:, strategy:, current_portal: nil, workspace: nil, workspace_id: nil, access_error_i18n_key: nil)
    case strategy
    when :current_only then resolve_current_only(user, current_portal, access_error_i18n_key)
    when :current      then resolve_current(user, current_portal)
    when :workspace    then resolve_from_workspace(user, workspace, workspace_id)
    else                    resolve_accessible(user)
    end
  end

  def resolve_current_only(user, current_portal, access_error_i18n_key)
    if current_portal && user.accessible_portal?(current_portal)
      Result.new(portal: current_portal)
    else
      Result.new(portal: nil, error: I18n.t(access_error_i18n_key || 'flash.portal.no_signup_access_error'))
    end
  end

  def resolve_current(user, current_portal)
    portal = current_portal if current_portal && user.accessible_portal?(current_portal)
    portal ||= user.compute_accessible_portal
    Result.new(portal: portal, skip_email: portal.blank?)
  end

  def resolve_from_workspace(user, workspace = nil, workspace_id = nil)
    ws = workspace || ::Workspace.find_by(display_id: workspace_id)
    return Result.new(portal: nil, skip_email: true) if ws.blank?

    ws_portals = Portal.where(id: ws.portal_ids_with_global_mapping).sort_by(&:created_at)
    portal = ws_portals&.find { |p| user.accessible_portal?(p) }
    Result.new(portal: portal, skip_email: portal.blank?)
  end

  def resolve_accessible(user)
    portal = user.compute_accessible_portal
    Result.new(portal: portal, skip_email: portal.blank?)
  end
end
