# frozen_string_literal: true

class ApiRequesterGroupsController < ApiApplicationController
  include StrongParams::RequesterGroup
  around_replica_for(actions: %i[requesters])

  before_action :validate_filter_params, only: [:index, :autocomplete]
  before_action_for_account :set_current_workspace, mode: :msp, only: :index
  before_action :load_objects, only: [:index, :autocomplete]
  skip_before_action :load_object, only: :autocomplete
  before_action_for_account :set_default_workspace, mode: :msp, only: :create
  before_action :build_object, only: [:create]
  before_action :render_on_error , only: [:update, :add_requesters, :remove_requesters]
  before_action :initialize_requesters, only: [:add_requesters, :remove_requesters]
  before_action :build_requesters_group_mapping , only: [:add_requesters]
  before_action :update_requesters_group_mapping , only: [:remove_requesters]
  before_action :load_requesters, only: [:requesters]
  before_action :check_requester_group_list_privilege , only: [:index]

  def autocomplete
    render_view(blueprint, @items, :ok, { view: :autocomplete, root: :requester_groups, include_workspace: local? })
  end

  def index
    render_view(blueprint, @items, :ok, { view: :public_api, root: :requester_groups })
  end

  def show
    super
    render_view(blueprint, @item, :ok, { view: :public_api, root: :requester_group })
  end

  def create
    # Only manual requester groups can be created via api/v2.
    @item.manual_addition = true
    if @item.save
      render_view(blueprint, @item, :ok, { view: :public_api, root: :requester_group })
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.update(params[cname])
      render_view(blueprint, @item, :ok, { view: :public_api, root: :requester_group })
    else
      render_custom_errors(@item)
    end
  end

  def requesters
    render_view(requester_blueprint, @requesters, :ok, { view: :requester_group_member, root: :requesters })
  end

  def add_requesters
    @item.save ? (head 200) : render_custom_errors(@item)
  end

  def remove_requesters
    render_data({ success: true }, status: :no_content)
  end

  private

  def mod
    :requester_groups
  end

  def blueprint
    Itil::RequesterGroupBlueprint
  end

  def requester_blueprint
    UserBlueprint
  end

  def load_objects
    @items = if current_action?('autocomplete')
      load_autocomplete_items
    elsif params[:requester_ids].present?
      requester_ids = params[:requester_ids].split(',').map(&:to_i).reject(&:zero?)
      group_ids = Account.current.requester_group_mappings.where(requester_id: requester_ids).pluck(:group_id) # Only Global
      groups = scoper.where(id: group_ids)
      super(groups.order(order_params))
    elsif params[:ids].present?
      base_scope = Workspace.current ? scoper : Account.current.requester_groups
      items = base_scope.where(id: params[:ids].split(',').map(&:to_i))
      items = items.order(order_params) if order_params.present?
      super(items)
    else
      super(scoper.order(order_params))
    end
  end

  def load_autocomplete_items
    return [] if params[:q].blank?
    if Account.current.msp_account_with_client_acl?
      accessible_workspace_ids = resolved_workspace_ids
      return [] if accessible_workspace_ids.blank?
    else
      accessible_workspace_ids = params[:workspace_ids]
    end
    workspace_ids = WorkspaceStrategies::Helpers::RequesterGroup.fetch('filterable_workspace_ids', accessible_workspace_ids)
    if Account.current.msp_ws_multi_select?
      filtered_records = WorkspaceStrategies::Helpers::RequesterGroup.fetch('filtered_requester_groups', params[:q])
    else
      filtered_records = Account.current.requester_groups.includes(:workspace).where('itil_requester_groups.name like ?', "%#{params[:q]}%")
    end
    filtered_records = filtered_records.where(workspace_id: workspace_ids) if workspace_ids.present?
    filtered_records = filtered_records.joins(:workspace).merge(Workspace.active_workspaces)
    paginate_items(filtered_records)
  end

  def resolved_workspace_ids
    params[:workspace_ids].present? ? params[:workspace_ids] & permissible_workspaces : permissible_workspaces
  end

  def permissible_workspaces
    WorkspaceStrategies::Helpers::User.fetch(:all_accessible_workspaces, current_user)
  end

  def load_requesters
    @requesters = paginate_items(requesters_scoper.select([:id, :name, :last_name, :email]))
  end

  def load_object
    @item = scoper.find(params[:id].to_i) rescue nil
    log_and_render_404 unless @item
  end

  def permit_cname
    :api_requester_group
  end

  def scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :requester_groups, workspace: Workspace.current, include_global: false).call
  end

  def requesters_scoper
    @item.requesters.includes(:member_workspaces)
  end

  def initialize_requesters
    @requester = params[:member_id].to_i
  end

  def render_on_error
    valid_requester = RequesterGroupDelegator.new({ requester_id: params[:member_id], workspace_id: params.dig(cname, :workspace_id) }, @item)
    render_custom_errors(valid_requester, true) if valid_requester.invalid?
  end

  def build_requesters_group_mapping
    req_grp_mapping = @item.requester_group_mappings.find_or_initialize_by(requester_id: @requester)
    req_grp_mapping.account = Account.current
    @item.association(:requester_group_mappings).add_to_target(req_grp_mapping)
  end

  def update_requesters_group_mapping
    requester_group = @item.requester_group_mappings.find_by(requester_id: @requester)
    requester_group ? requester_group.destroy : log_and_render_404
  end

  def set_default_workspace
    params[cname][:workspace_id] = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if params[cname][:workspace_id].blank?
  end

  def validate_params
    requester_group_params = RequesterGroupConstants::FIELDS
    params[cname].permit(*(requester_group_params))
    requester_group_error = ApiRequesterGroupValidation.new(params[cname], @item)
    render_custom_errors requester_group_error, true unless requester_group_error.valid?
  end

  def validate_filter_params
    permit_filter_params
    process_workspace_id
    validate_requester_group_filter
  end

  def permit_filter_params
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, :workspace_id, :workspace_ids, :q, :qf, :requester_ids, :ids)
  end

  # For now allowing workspace_id params to accept comma seperated workspace ids, Can be cleaned once we migrate to workspace_ids
  # TODO: Remove workspace_id param once we migrate to workspace_ids
  # eg: workspace_id=1,2,3 or workspace_id=1
  # eg: workspace_ids=1,2,3 or workspace_ids=1
  def process_workspace_id
    if index?
      params[:workspace_id] = params[:workspace_id].to_i if params[:workspace_id].present?
    else
      workspace_ids = params.delete(:workspace_id) || params[:workspace_ids]
      params[:workspace_ids] = workspace_ids.split(',').map(&:to_i) if workspace_ids.present?
    end
  end

  def validate_requester_group_filter
    requester_group_filter = ApiRequesterGroupFilterValidation.new(params, nil, true)
    render_errors(requester_group_filter.errors, requester_group_filter.error_options) unless requester_group_filter.valid?
  end

  def order_params
    params[:order_by] ? { params[:order_by] => params[:order_type] || RequesterGroupConstants::DEFAULT_ORDER_TYPE } : {}
  end

  def check_requester_group_list_privilege
    render_request_error :access_denied, 403 unless private_api? || privilege?(:view_contacts)
  end
end
