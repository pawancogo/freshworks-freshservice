# frozen_string_literal: true
class WorkspaceFiltersController < ApiApplicationController
  include Helpdesk::Utils::LocaleMethods

  around_replica_for(actions: %i[index show])
  before_action :load_workspace_filters, only: :index
  before_action :check_visibility, only: [:show, :star, :unstar]
  before_action :check_user_permission, only: [:update, :destroy]
  before_action :process_update_filter, only: :update
  before_action :set_locale, only: [:show]

  def index
    render '/response'
  end

  def create
    if @item.save
      load_response_data
      render_201_with_location(template_name: '/response')
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.save
      load_response_data
      render '/response'
    else
      render_custom_errors(@item)
    end
  end

  def show
    load_response_data
    render '/response'
  end

  def star
    ids = current_user.starred_workspace_filters
    unless ids.include?(@item[:id])
      current_user.starred_workspace_filters = (ids << @item[:id]) & (scoper.ids + CustomWorkspaceFilter.default_and_featured_views.map { |df| df[:id] })
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_workspace_filters: current_user.starred_workspace_filters }))
    end
    @response_data = { starred_workspace_filters: current_user.starred_workspace_filters }
    render '/response'
  end

  def unstar
    ids = current_user.starred_workspace_filters
    if ids.include?(@item[:id])
      ids.delete(@item[:id])
      current_user.starred_workspace_filters = ids & (scoper.ids + CustomWorkspaceFilter.default_and_featured_views.map { |df| df[:id] })
      current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(agent_preferences: { starred_workspace_filters: current_user.starred_workspace_filters }))
    end
    @response_data = { starred_workspace_filters: current_user.starred_workspace_filters }
    render '/response'
  end

  private

  def nscname
    'workspace_filter'
  end

  def scoper
    current_account.workspace_filters
  end

  def load_object
    @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
    log_and_render_404 if @item.nil?
  end

  def validate_params
    # In legacy UI we can create a filter without query hash and to achieve same in V2 added this check
    params[cname][:query_hash] = '[]' if params[cname][:query_hash].blank?
    permitted_fields = WorkspaceFilterConstants.permitted_fields
    params[cname] = params[cname].permit(permitted_fields)
    workspace_filter = CustomWorkspaceFilterValidation.new(params[cname])
    render_custom_errors(workspace_filter, true) unless workspace_filter.valid?(action)
  end

  def sanitize_params
    handle_visibility_param if params[cname].key?(:visibility)
    params[cname][:query_hash] = nil if params[cname][:advanced_query_hash].present?
    ParamsHelper.assign_and_clean_params(
      { name: :filter_name, query_hash: :data_hash, advanced_query_hash: :advanced_data_hash, order_by: :wf_order, order_type: :wf_order_type, per_page: :wf_per_page },
      params[cname]
    )
  end

  def handle_visibility_param
    visibility = params[cname].delete(:visibility)
    group_id = params[cname].delete(:group_id)
    unless privilege?(:view_workspace)
      visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
      group_id = nil
    end
    params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
  end

  def load_workspace_filters
    custom_views  = get_custom_workspace_views
    # default views are un-editable by default
    default_views = CustomWorkspaceFilter.default_and_featured_views

    editable_views, _uneditable_views = split_views(custom_views)
    wks_filters = custom_views + default_views

    @response_data = { workspace_filters: wks_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
  end

  def get_custom_workspace_views
    scoper.my_workspace_filters(current_user).map do |filter|
      custom_view = { id: filter.id, name: CGI.unescapeHTML(filter.name), user_id: filter.accessible.user_id, default: false }
      custom_view
    end
  end

  def check_visibility
    return unless @item.is_a?(filter_class)
    access_denied unless @item.permission?(current_user)
  end

  def check_user_permission
    access_denied unless @item.is_a?(CustomWorkspaceFilter) && (@item.accessible.user_id == current_user.id || privilege?(:manage_workspace))
  end

  def build_object
    set_model_query_hash
    @item = CustomWorkspaceFilter.deserialize_from_params(params[cname])
    @item.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    @item.visibility = params[cname][:visibility]
    render_custom_errors(@item) if @item.validate!
  end

  def process_update_filter
    set_model_query_hash
    @item.deserialize_from_params(params[cname])
    @item.visibility = params[cname][:visibility]
    render_custom_errors(@item) if @item.validate!
  end

  def set_model_query_hash
    params[cname][:wf_model] = 'Workspace'
    params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format unless params[cname][:data_hash] == '[]'
  end

  def transform_single_response(item)
    return item unless item[:query_hash]
    query_hash_key = :query_hash
    transform_queries(item, query_hash_key)
    item[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] if Workspace.single_workspace_mode && item[:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
    item
  end

  def transform_queries(item, query_hash_key)
    result_hash = query_hash_class.new(item[query_hash_key], current_context, query_hash_key.eql?(:advanced_query_hash)).to_json
    item[query_hash_key] = result_hash[:query_hash]
    item[:meta] = result_hash[:meta] if result_hash[:meta].present?
  end

  def required_attributes
    blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view))
  end

  def blueprint
    WorkspaceFilterBlueprint
  end

  def fetch_default_filter
    CustomWorkspaceFilter.default_and_featured_views.detect { |f| f[:id] == params[:id] }
  end

  def root_key
    :workspace_filter
  end

  def filter_class
    CustomWorkspaceFilter
  end

  def query_hash_class
    Workspaces::WorkspaceQueryHelper
  end

  def load_response_data
    @response_data = { root_key => transform_single_response(required_attributes) }
  end
end
