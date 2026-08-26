class Helpdesk::CommonsController < ApplicationController

  skip_before_action :check_privilege, :verify_authenticity_token
  before_action { |c| c.check_portal_scope :anonymous_tickets }
  before_action :set_native_mobile, only: [:group_agents]

  before_action :group_agent_fields_editable?, only: [:group_agents]

  AGENT_GROUP_FIELD_TYPES = %w(default_group default_agent).deep_freeze

  def group_agents
  	group_id = params[:id]
    assigned_agent = params[:agent]
    workspace_id = params[:workspace_id]
    blank_value = !params[:blank_value].blank? ? params[:blank_value] : "..."
    blank_value = Helpdesk::HtmlSanitizer.clean(blank_value)
    if group_id.present?
      group = current_account.groups.find(group_id)
      @agents = group.assignable_agent_groups.filter { |obj| obj.user.presence }.sort_by { |obj| obj.user.name.downcase }
    elsif Workspace.multi_workspace_mode? && workspace_id.present?
      workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
      @agents = WorkspaceStrategies::Helpers::Agent.fetch('bound_identifier', workspace, current_account).agents_from_cache
    else
      @agents = current_account.agents_from_cache
    end
    respond_to do |format|
      format.html {
        render :partial => "group_agents", :locals =>{ :assigned_agent => assigned_agent, :blank_value => blank_value }
      }
      format.nmobile do
        array = []
        @agents.each do |agent_group|
          array << agent_group.user.to_mob_json(root: false)
        end
        render json: array
      end
    end
  end

  def workspace_groups
    workspace_id = params[:id]
    assigned_group = params[:group]
    blank_value = params[:blank_value].presence || "..."
    blank_value = Helpdesk::HtmlSanitizer.clean(blank_value)
    # adding this to list only active groups when global workspace is selected.
    if params[:portal] && workspace_id.to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
       active_workspaces = current_account.workspaces_from_cache.active_workspaces.pluck(:display_id)
       @groups = current_account.groups_from_cache.select { |g| active_workspaces.include?(g.workspace_id) }
    elsif workspace_id.present?
      workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
      @groups = Workspace.bound_identifier(workspace).groups_from_cache.sort_by { |obj| obj.name.downcase }
    else
      @groups = current_account.groups_from_cache
    end
    respond_to do |format|
      format.html { render partial: "workspace_groups", locals: { assigned_group: assigned_group, blank_value: blank_value } }
    end
  end

  def capture_feedback
    params[:feedback][:feedback_subject] = "[#{params[:module]}]: "
    params[:feedback][:feedback_mail_type] = "#{params[:module]} Feedback"
    SubscriptionNotifier.get_feedback(current_account, current_user, params[:feedback]).deliver_custom
    @response_data = { status_code: :ok }
    render '/response'
  end

  private

  def group_agent_fields_editable?
    unless current_user && current_user.agent?
      if params['module_type'] == 'change'.freeze
        current_account.change_fields_from_cache.map do |field| 
          if AGENT_GROUP_FIELD_TYPES.include?(field.field_type)
            access_denied unless field.field_options && field.field_options.dig(:meta, :editable_in_portal)  
          end
        end
      else
        fields_count = current_account.ticket_fields.where(:default => true, :name => ["group", "agent"].freeze, :editable_in_portal => true).count
        access_denied unless fields_count == 2
      end
    end
  end

end
