# encoding: utf-8
class GroupsController < Admin::AdminController
  include GroupsHelper
  include StrongParams::Group
  before_action :validate_ws
  before_action :redirect_non_esm_endpoints, if: -> { request.path.include?('/groups') }
  before_action :load_item, only: [:show, :edit, :update, :destroy]
  before_action :validate_and_assign_workspace_id, only: [:create, :update]
  before_action :validate_leaders_params, only: [:create, :update], if: -> { Account.current.secret_groups_enabled? }
  before_action :build_agent_groups_attributes, only: [:create, :update]
  before_action :build_disable_approval, only: [:update], if: -> { Account.current.secret_groups_enabled? }
  before_action :build_delete_rest_group_approval, only: [:destroy], if: -> { Account.current.secret_groups_enabled? }
  before_action :load_object, :validate_business_calendar_id, only: [:create]
  before_action :filter_records, only: [:index]

  def index
    respond_to do |format|
      format.html { render :template => "/itil/shared/itil_groups"}
      format.xml  { render :xml => @groups.to_xml(:except=>:account_id) }
      format.json { render :json => @groups.to_json(:except=>:account_id) }
    end
  end

  def show
    respond_to do |format|
      format.html{ redirect_to :action => 'edit' }
      format.xml  { render :xml => @group.to_xml(:except=>:account_id) }
      format.json { render :json => @group.to_json(:except=>:account_id) }
    end
  end

  def new
    @group = scoper.new
     respond_to do |format|
      format.html # new.html.erb
      format.xml  { render :xml => @group }
    end
  end

  def edit
      respond_to do |format|
      format.html # edit.html.erb
      format.xml  { render :xml => @group }
    end
  end

  def create
     if !@group.errors.present? && @group.save
      respond_to do |format|
        format.html { redirect_to(redirect_groups_url(params[:workspace_id])) }
        format.xml { render :xml=>@group.to_xml({:except=>[:account_id]}), :status => :created }
        format.json { render :json=>@group.to_json({:except=>[:account_id]}), :status => :created }
      end
     else
      respond_to do |format|
        format.html { render :action => 'new' }
        format.xml { render xml: @group.errors }
        format.json {
          result = {:errors=>@group.errors.full_messages }
          render :json => result.to_json
        }
      end
     end
  end

  def update
    assign_business_calendar_id
    respond_to do |format|
      if !@group.errors.present? && @group.update(params[nscname])
        format.html do
          redirect_to(redirect_groups_url(params[:workspace_id]), notice: I18n.t('group.groups_updated_successfully'))
        end    
        format.xml { head :ok }
        format.json do
          head :ok
        end
      else
        format.html { render :action => "edit" }
        format.xml  { render :xml => @group.errors, :status => :unprocessable_entity }
        format.json { 
          result = {:errors=>@group.errors.full_messages }
          render :json => result.to_json }
      end
    end
    
  end
  
  def destroy
    if params.dig(:group, :approval_module_mappings_attributes).present?
      @group.update(params[nscname].permit(*accessible_permit_keys))
    else
      @group.destroy
    end

    respond_to do |format|
      format.html {}
      format.xml  { head :ok }
      format.json { head :ok }
    end
  end

  def fetch_groups
    @groups = scoper.order(:name)
    render partial: "list"
  end

protected

  def nscname
    return 'group'
  end
  

private

  def scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: Workspace.current).call
  end

  def load_item
    @group = scoper.find(params[:id])
  end

  def load_object
    @business_calendar = params[nscname].delete(:business_calendar)
    @agent_ids = params[nscname].delete(:agent_list)
    @group = scoper.new(params[nscname])
    @group.business_calendar_id = @business_calendar
  end

  def accessible_permit_keys
    permitted_keys = super | [:business_calendar, :leader_list, :agent_list, :observer_list]
    permitted_keys.delete(:business_function) if current_account.msp?
    permitted_keys
  end

  def build_agent_groups_attributes
    params[nscname].extract!(:restricted, :leaders, :approval_required) unless current_account.restricted_groups_enabled_esm_or_non_esm_account?

    return unless params[:group][:agent_list]
    agent_list_hash = []
    approval_module_hash = []
    observer_list_arr = (params[:group][:observer_list].try(:split, ",") || []).map(&:strip).map(&:to_i)
    agent_list_arr = params[:group][:agent_list].split(",").map(&:strip).map(&:to_i)
    agent_list_arr = remove_invalid_users(agent_list_arr)
    @existing_agent_groups = @group.present? ? @group.agent_groups.index_by(&:user_id) : {}
    unless @group&.approval_required || params[:group][:approval_required]&.to_bool
      agent_list_hash += build_agent_list_hash(agent_list_arr, observer_list_arr, @leaders_array)
    else
      existing_leaders = @group.present? ? @group.leaders.map(&:id) : []
      pending_approvals = @group.present? ? @group.approval_module_mappings.agent_actions.requested.index_by(&:actionable_data) : {}
      new_agent_groups = agent_list_arr - @existing_agent_groups.keys - pending_approvals.keys
      new_leaders = @leaders_array - existing_leaders - pending_approvals.keys
      leader_addition = new_agent_groups & new_leaders
      new_agent_groups -= leader_addition
      leader_conversion = new_leaders - leader_addition
      old_leaders = @leaders_array - new_leaders - pending_approvals.keys
      new_observers = new_agent_groups & observer_list_arr
      new_members = new_agent_groups - new_observers
      approval_module_hash += build_approval_mapping_hash(new_members, :member_addition)
      approval_module_hash += build_approval_mapping_hash(new_observers, :observer_addition)
      if @group&.approval_required
        observer_leader_addition = leader_addition & observer_list_arr
        member_leader_addition = leader_addition - observer_leader_addition
        approval_module_hash += build_approval_mapping_hash(member_leader_addition, :member_leader_addition)
        approval_module_hash += build_approval_mapping_hash(observer_leader_addition, :observer_leader_addition)
        approval_module_hash += build_approval_mapping_hash(leader_conversion, :grant_leader_permission)
      end
      final_leaders = (@group.nil? || !@group.approval_required) ? @leaders_array : old_leaders
      final_agent_list = @existing_agent_groups.slice(*agent_list_arr).keys | final_leaders
      agent_list_hash += build_agent_list_hash(final_agent_list, observer_list_arr, final_leaders)
      approval_module_hash += set_approval_cancellation(pending_approvals.except(*agent_list_arr).values)
    end
    @existing_agent_groups.except(*agent_list_arr).values.each do |agent_group|
      agent_list_hash << { id: agent_group.id, _destroy: 1}
    end

    params[:group][:agent_groups_attributes] = agent_list_hash
    params[:group][:approval_module_mappings_attributes] = approval_module_hash
    params[:group].delete(:leader_list)
    params[:group].reject! { |k| ["observer_list", "agent_list"].freeze.include?(k) }
  end

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
  def build_disable_approval
    return unless @group.restricted && @group.approval_required
      params[:group][:approval_module_mappings_attributes] ||= []
    if params[:group].key?(:restricted) && !params[:group][:restricted]&.to_bool
      params[:group][:approval_module_mappings_attributes] += build_group_approval_mapping_hash(:disable_restriction) unless @group.admin_approvals_pending?
      params[nscname].extract!(:restricted, :approval_required)
    elsif params[:group].key?(:approval_required) && !params[:group][:approval_required]&.to_bool
      params[:group][:approval_module_mappings_attributes] += build_group_approval_mapping_hash(:disable_approval) unless @group.admin_approvals_pending?
      params[nscname].extract!(:approval_required)
    end
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity

  def build_delete_rest_group_approval
    return unless @group.restricted && @group.approval_required
    return render if @group.admin_approvals_pending?
    params[:group] = {}
    params[:group][:approval_module_mappings_attributes] = build_group_approval_mapping_hash(:delete_restricted_group)
  end

  def validate_leaders_params
    return unless params.key?(:group)
    @leaders_array = (params[:group][:leader_list].try(:split, ',') || []).map(&:strip).map(&:to_i)
    @leaders_array = remove_invalid_users(@leaders_array)
  end

  def remove_invalid_users(agent_list)
    (agent_list & Account.current.agents_details_from_cache.map(&:id))
  end

  def build_approval_mapping_hash(user_ids = [], actionable_method)
    approval_hash = []
    user_ids.each do |user_id|
      approval_hash << {
        actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[actionable_method],
        approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
        actionable_data: user_id
      }
    end
    approval_hash
  end

  def redirect_groups_url(workspace_id)
    return workspaces_agent_groups_url(workspace_id)
    agent_groups_url
  end

  def build_group_approval_mapping_hash(actionable_method)
    [{
      actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[actionable_method],
      approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]
    }]
  end

  def build_agent_list_hash(user_ids = [], observer_list = [], leader_list = [])
    array_of_agents_hash = []
    user_ids.each do |user_id|
      agents_hash = {
        id: @existing_agent_groups[user_id].try(:id),
        user_id: user_id,
        observer: current_account.agent_assignability_enabled? && observer_list.include?(user_id),
        leader: current_account.secret_groups_enabled? && leader_list.include?(user_id)
      }
      agents_hash[:workspace_id] = params[:group][:workspace_id]
      array_of_agents_hash << agents_hash
    end
    array_of_agents_hash
  end

  def set_approval_cancellation(approval_module_mappings)
    approval_hash = []
    approval_module_mappings.each do |approval_mapping|
      approval_hash << { id: approval_mapping.id, approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled]}
    end
    approval_hash
  end

  def validate_and_assign_workspace_id
    # write case to check the workspace id is correct.
    params[nscname][:workspace_id] = params[:workspace_id]
  end

  def redirect_non_esm_endpoints
    # Redirect old index, show, new, edit endpoints in esm enabled account.
    # In groups controller there is no show page, show is redirecting to edit only.
    # There is very unlikely that any destroy, update or create call will be triggered by ui as there is no link, still we redirect all the endpoint to appropriate esm endpoint
    redirect_to resource_locator('agent_groups', :index) if %w(index create).include?(params[:action])
    redirect_to resource_locator('agent_group', :edit, id: params[:id]) if %w(edit show update destroy).include?(params[:action])
    redirect_to resource_locator('agent_group', :new ) if %w(new).include?(params[:action])
  end

  def allowed_to_access?
    super
  end

  def validate_business_calendar_id
    return if @group.business_calendar_id.nil?
    @group.errors.add(:business_hours, I18n.t('validation.invalid_value')) unless valid_business_calendar?(@group.workspace_id, @group.business_calendar_id)
  end

  def valid_business_calendar?(workspace_id, business_calendar_id)
    Workspace.find_by(display_id: workspace_id).business_calendar.exists?(business_calendar_id)
  end

   def assign_business_calendar_id
    business_calendar_id = params[nscname].delete(:business_calendar)
    return if business_calendar_id.blank?
    business_calendar_id = business_calendar_id.to_i
    workspace_id = Workspace.current.try(:display_id) || @group.workspace_id
    if valid_business_calendar?(workspace_id, business_calendar_id)
      @group.business_calendar_id = business_calendar_id
    else
      @group.errors.add(:business_hours, I18n.t('validation.invalid_value'))
    end
  end

  def validate_ws
    render_404 unless WorkspaceStrategies::Visible.new(module_type: :groups, workspace: Workspace.current).call
  end

  def filter_records
    @groups = scoper.order(:name).paginate(per_page: 20, page: [params[:page].to_i, 1].max)
  end
end
