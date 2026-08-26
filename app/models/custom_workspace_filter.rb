# frozen_string_literal: true

class CustomWorkspaceFilter < Wf::Filter
  include VisibilityAttributesConcern
  include Cache::Memcache::CustomWorkspaceFilter
  after_create :create_accessible
  after_update :save_accessible

  after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
  after_commit :clear_cache, on: :update
  attr_accessor :query_hash

  def initialize(model_class = 'CustomWorkspaceFilter', opts = nil)
    super(model_class, opts)
  end

  def create_accessible
    accessibles << Admin::UserAccess.new( {account_id: account_id }.merge(permitted_visibility_attributes) ) if visibility.present?
    save
  end

  def save_accessible
    return if visibility.blank?

    accessible.update(permitted_visibility_attributes)
  end

  DEFAULT_FILTERS = {
    'all' => [{'condition' => 'state', 'operator' => 'is_in', 'value' => '0,1,3', 'type' => 'default'}],
    'active' => [{'condition' => 'state', 'operator' => 'is_in', 'value' => '1', 'type' => 'default'}],
    'inactive' => [{'condition' => 'state', 'operator' => 'is_in', 'value' => '3', 'type' => 'default'}]
  }.deep_freeze

  DEFAULT_VISIBLE_FILTERS = %w( all active inactive)

  def self.default_visible_filters
    DEFAULT_VISIBLE_FILTERS
  end

  def self.default_and_featured_views
    default_visible_filters.filter_map do |i|
      {
        id: i,
        name: i,
        default: true
      }
    end
  end

  def permission?(user)
    (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id) or (accessible.group_agents? and !user.agent_groups.find_by(group_id: accessible.group_id).nil?) or (accessible.workspace_agents? && user.user_workspaces_exclude_global(:view_workspace).map(&:display_id).include?(workspace_id))
  end

  def self.get_query_hash(filter_name)
    default_filter = self.default_filter
    default_filter[filter_name]
  end

  def self.default_filter
    DEFAULT_FILTERS
  end

  def deserialize_from_params(params)
    reset_conditions
    assign_basic_params(params)
    assign_fields(params)
    assign_action_hash(params)
    self
  end

  def reset_conditions
    @conditions = []
  end

  def assign_basic_params(params)
    assign_core_params(params)
    assign_pagination_params(params)
    assign_filter_fields(params)
  end

  def assign_core_params(params)
    assign_match_and_key(params)
    assign_model_and_format(params)
    assign_group_and_query(params)
    assign_sort_and_order_type(params)
    assign_context_and_order(params)
    assign_id_and_name(params)
  end

  def assign_match_and_key(params)
    @match = params[:wf_match] || :and
    @key   = params[:wf_key] || id.to_s
  end

  def assign_model_and_format(params)
    self.model_class_name = params[:wf_model] if params[:wf_model]
    @html_format = params[:html_format] || false
  end

  def assign_group_and_query(params)
    @select_only = params[:select_only]
    @group_by    = params[:group_by]
    @raw_query   = params[:raw_query]
    @using_pagy  = params[:pagy] || false
    @custom_sort = params[:custom_sort]
  end

  def assign_sort_and_order_type(params)
    @order_type = ApiWorkspaceConstants::SORT_ORDER_FIELDS.map { |x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
  end

  def assign_context_and_order(params)
    @current_context = Account.current
    @order = params[:wf_order].presence || default_order
  end

  def assign_id_and_name(params)
    self.id   = params[:wf_id].to_i if params[:wf_id].present?
    self.name = params[:filter_name].to_s.strip if params[:filter_name].present?
  end

  def assign_pagination_params(params)
    @per_page           = params[:wf_per_page] || default_per_page
    @page               = params[:page] || 1
    @without_pagination = params[:without_pagination] if params[:without_pagination]
  end

  def assign_filter_fields(params)
    @filter_fields_to_select = params[:select_fields] if params[:select_fields]
  end

  def assign_fields(params)
    @fields = []
    return if params[:wf_export_fields].blank?
    params[:wf_export_fields].split(',').each do |fld|
      @fields << fld.to_sym
    end
  end

  def assign_action_hash(params)
    action_hash = []
    if params[:data_hash].present?
      action_hash = params[:data_hash]
      action_hash = ActiveSupport::JSON.decode(params[:data_hash]) unless params[:data_hash].is_a?(Array)
    end
    action_hash = self.class::DEFAULT_FILTERS['all'] if params[:data_hash].blank?
    self.query_hash = action_hash
  end

  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page
    params[:data_hash] = query_hash
    params
  end
end
