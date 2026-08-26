# frozen_string_literal: true
class ScenarioAutomationsController < ApiApplicationController
  include Helpdesk::AccessibleElements

  before_action :validate_workspace_id, if: -> { Workspace.multi_workspace_mode? }

  def index
    render_view(VaRuleBlueprint, accessible_scenarios(params[:workspace_id]), 200, {view: :public_api, root: :scenario_automations, access_types: @access_types})
  end

  private

  def accessible_ws
    @accessible_ws ||= current_user.user_workspaces_exclude_global(:manage_tickets).map(&:display_id)
  end

  def validate_workspace_id
    render_errors({ workspace_id: :invalid_id}, {id: params[:workspace_id].to_i}) if Workspace.multi_workspace_mode? && params[:workspace_id].present? && accessible_ws.exclude?(params[:workspace_id].to_i)
  end

  def validate_filter_params
    additional_fields = Workspace.multi_workspace_mode? ? [:workspace_id] : []
    super(additional_fields)
  end
end
