# frozen_string_literal: true
class Ticket::TicketFiltersController < Ticket::ApplicationController
  include Ticket::TicketFilterMethods
  include Helpdesk::Utils::LocaleMethods

  around_replica_for(actions: %i[index show])
  before_action :load_ticket_filters, only: :index
  before_action :validate_and_sanitize_mobile_params, only: [:show]
  before_action :check_hidden_filter, only: [:star, :unstar]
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
    ids = current_user.starred_ticket_filters
    unless ids.include?(@item[:id])
      current_user.starred_ticket_filters = (ids << @item[:id]) & (scoper.ids + ::Ticket::TicketsFilter.default_and_featured_views.map { |df| df[:id] })
      current_user.update_columns(text_uc01: current_user.text_uc01)
    end
    @response_data = { starred_ticket_filters: current_user.starred_ticket_filters }
    render '/response'
  end

  def unstar
    ids = current_user.starred_ticket_filters
    if ids.include?(@item[:id])
      ids.delete(@item[:id])
      current_user.starred_ticket_filters = ids & (scoper.ids + ::Ticket::TicketsFilter.default_and_featured_views.map { |df| df[:id] })
      current_user.update_columns(text_uc01: current_user.text_uc01)
    end
    @response_data = { starred_ticket_filters: current_user.starred_ticket_filters }
    render '/response'
  end

  private
  
    def nscname
      "ticket_filter"
    end

  def scoper
    current_account.ticket_filters
  end

  def load_object
    @item = params[:id].integer? ? scoper.find_by(id: params[:id]) : fetch_default_filter
    log_and_render_404 if @item.nil?
  end

  def validate_params
    # In legacy UI we can create a filter wihtout query hash and to achieve same in V2 added this check
    params[cname][:query_hash] = '[]' if params[cname][:query_hash].blank?
    permitted_fields = Ticket::TicketFilterConstants.permitted_fields
    permitted_fields |= Ticket::ApiTicketConstants::WORKSPACE_FIELD
    params[cname] = params[cname].permit(permitted_fields)
    ticket_filter = Ticket::CustomTicketFilterValidation.new(params[cname])
    render_custom_errors(ticket_filter, true) unless ticket_filter.valid?(action)
  end

  def validate_url_params
    additional_permitted_params = is_native_mobile? ? [:transform_workspace] : []
    params.permit(*ApiConstants::DEFAULT_PARAMS, *additional_permitted_params)
  end

  def sanitize_params
    if params[cname].key?(:visibility) # as update filter case visibility is optional
      visibility = params[cname].delete(:visibility)
      group_id = params[cname].delete(:group_id)
      unless privilege?(:manage_agents)
        visibility = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me]
        group_id = nil
      end
      params[cname][:visibility] = { visibility: visibility, user_id: current_user.id, group_id: group_id }
    end
    params[cname][:query_hash] = nil if params[cname][:advanced_query_hash].present?
    ParamsHelper.assign_and_clean_params({name: :filter_name, query_hash: :data_hash, advanced_query_hash: :advanced_data_hash, order_by: :wf_order, order_type: :wf_order_type, per_page: :wf_per_page}, params[cname])
  end

  def validate_and_sanitize_mobile_params
    return unless params.key?(:transform_workspace)
    render_request_error(:invalid_value_for_boolean, :bad_request, name: 'transform_workspace') and return unless %w(true false).include?(params[:transform_workspace])
    params[:transform_workspace] = params[:transform_workspace].to_bool
  end

  def load_ticket_filters
    custom_views  = get_custom_ticket_views
    # default views are un-editable by default
    default_views = ::Ticket::TicketsFilter.default_and_featured_views

    editable_views, _uneditable_views = split_views(custom_views)
    ticket_filters = custom_views + default_views

    @response_data = { ticket_filters: ticket_filters, meta: { editable_filter_ids: editable_views.map { |f| f[:id] } } }
  end

  def get_custom_ticket_views
    scoper.my_ticket_filters(current_user).filter_map do |filter|
      custom_view = { id: filter.id, name: CGI.unescapeHTML(filter.name), user_id: filter.accessible.user_id, default: false }
      custom_view[:advanced] = filter.data[:advanced_data_hash].present?
      custom_view
    end
  end

  def check_visibility
    return unless @item.is_a?(filter_class)
    access_denied unless @item.has_permission?(current_user)
  end

  def check_user_permission
    access_denied unless @item.is_a?(Helpdesk::Filters::CustomTicketFilter) && (@item.accessible.user_id == current_user.id || privilege?(:manage_agents))
  end

  def build_object
    set_model_query_hash
    @item = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params(params[cname])
    @item.workspace_id = params[cname][:workspace_id]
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
    params[cname][:wf_model] = 'Helpdesk::Ticket'
    if params[cname][:advanced_data_hash].present?
      params[cname][:advanced_data_hash] = query_hash_class.new(params[cname][:advanced_data_hash], current_context, true).to_system_format
    else
      params[cname][:data_hash] = query_hash_class.new(params[cname][:data_hash], current_context).to_system_format unless params[cname][:data_hash] == '[]'
    end
  end

  def transform_single_response(item)
    return item unless item[:query_hash] || item[:advanced_query_hash]
    # transform query hash/advanced query hash to a presentable form
    query_hash_key = item[:advanced_query_hash].present? ? :advanced_query_hash : :query_hash
    transform_queries(item, query_hash_key)
    item[:visibility] = Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents] if Workspace.single_workspace_mode && item[:visibility] == Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents]
    item
  end

  def transform_queries(item, query_hash_key)
    result_hash = query_hash_class.new(item[query_hash_key], current_context, query_hash_key.eql?(:advanced_query_hash), params[:transform_workspace]).to_json
    item[query_hash_key] = result_hash[:query_hash]
    item[:meta] = result_hash[:meta] if result_hash[:meta].present?
  end

  def required_attributes
    return @item if spam_or_deleted_filter?
    blueprint.render_as_hash(@item, view: (@item.is_a?(filter_class) ? :public_api : :default_filter_view))
  end

  def blueprint
    ::Ticket::TicketFilterBlueprint
  end

  def spam_or_deleted_filter?
    Ticket::TicketFilterConstants.excluded_conditions.include?(@item[:id])
  end

  def fetch_default_filter
    ::Ticket::TicketsFilter.default_and_featured_views.detect { |f| f[:id] == params[:id] } || ::Ticket::TicketsFilter.default_dashboard_hidden_views.detect { |f| f[:id] == params[:id] }
  end

  def root_key
    :ticket_filter
  end

  def filter_class
    Helpdesk::Filters::CustomTicketFilter
  end

  def query_hash_class
    ::Ticket::TicketFilterQueryHash
  end

  def load_response_data
    @response_data = { root_key => transform_single_response(required_attributes) }
  end

  def check_hidden_filter
    render_request_error(:invalid_filter, :bad_request) if Ticket::TicketsFilter::MY_DASHBOARD_HIDDEN_FILTERS.include?(params[:id])
  end

  def validatable_workspace_id
    # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
    (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
  end

  def current_context
    return Account.current.global_workspace_from_cache if @item && @item[:default]
    return @item.workspace if @item && !@item[:default]
    super
  end
end
