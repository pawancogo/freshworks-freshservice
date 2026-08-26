class Onboarding::Filters::CustomRequestFilter < Wf::Filter
  include VisibilityAttributesConcern
  include Onboarding::FilterConstants
  include Cache::Memcache::Onboarding::Filters::CustomRequestFilter
  include Onboarding::Search::RequestSearch

  MODEL_NAME = "Onboarding"

  attr_accessor :query_hash


  has_many :dashboard_widgets, -> {
    where(module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding])
  }, class_name: 'Dashboard::Widget', foreign_key: 'filter_id'

  after_commit :update_dashboard, on: :update, if: -> { Account.current.custom_dashboard_enabled? && access_restricted? }

  before_destroy :update_dashboard, if: -> { Account.current.custom_dashboard_enabled? }

  after_create :create_accessible
  after_update :save_accessible
  after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
  after_commit :clear_cache, on: :update

  def self.deleted_condition(input)
    { "condition" => "deleted", "operator" => "is", "value" => input}
  end

  def self.create_at_condition(input)
    { "condition" => "created_at", "operator" => "is_greater_than", "value" => input}
  end

  DEFAULT_FILTERS ={
    my_open: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => OPEN.join(',')}, { 'condition' => 'requester_id', 'operator' => 'is_in', 'value' => '0'}, create_at_condition('six_months')],
    all_open: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => OPEN.join(',')}, create_at_condition('six_months')],
    my_completed: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => CLOSED}, { 'condition' => 'requester_id', 'operator' => 'is_in', 'value' => '0'}, create_at_condition('six_months')],
    all: [create_at_condition('six_months')]
  }

  DEFAULT_FILTERS_FOR_SEARCH = {
    all_open: "status:#{OPEN.join(',')}"
    }.deep_freeze

  DEFAULT_FILTER_NAMES = [:my_open, :my_completed].deep_freeze

  def default_filter_for_es_search(filter_name)
    filter_name = filter_name.to_sym
    Time.use_zone(User.current.time_zone) do
      if DEFAULT_FILTER_NAMES.include?(filter_name)
        "#{safe_send("#{filter_name}_filter")} AND #{created_months_ago(6)}"
      else
        filter = DEFAULT_FILTERS_FOR_SEARCH[filter_name]
        filter ? "#{filter} AND #{created_months_ago(6)}" : all_onb_request_filter
      end
    end
  end

  def created_months_ago(months = 1)
    "created_at:>'#{Time.zone.now.ago(months.month).beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.utc.iso8601}'"
  end

  def all_onb_request_filter
    "#{created_months_ago(6)}"
  end

  def my_open_filter
    "status:#{OPEN.join(',')} AND requester_id:#{User.current&.id.to_i}"
  end

  def my_completed_filter
    "status:#{CLOSED} AND requester_id:#{User.current&.id.to_i}"
  end

  def default_filter(filter_name, from_export = false)
    default_value = from_export ? :all : :my_open
    filter_name = filter_name.blank? ? default_value : filter_name.to_sym
    onb_default_filter = DEFAULT_FILTERS
    self.name = (onb_default_filter.key?(filter_name) ? filter_name : default_value).to_s
    filter_name = filter_name.to_sym unless filter_name.blank?
    onb_default_filter.fetch(filter_name, onb_default_filter[default_value])
  end

  def get_module_name
    :onboarding
  end

  def initialize_filter_params(params)
    @conditions = []
    @match = :and
    @key                  = params[:wf_key] || id.to_s
    @per_page             = params[:wf_per_page] || default_per_page
    @page                 = params[:page] || 1
    @order_type           = params[:wf_order_type] || default_order_type
    @order                = params[:wf_order] || default_order
    @count_only           = params[:count_only] || false
    @personalised_columns = params[:personalised_columns] if params[:personalised_columns]
  end

  def self.get_query_hash(filter_name)
    default_filter = DEFAULT_FILTERS
    default_filter[filter_name.to_sym]
  end

  def create_accessible
    accessibles << Admin::UserAccess.new( {account_id: account_id }.merge(permitted_visibility_attributes) ) if visibility.present?
    save
  end

  def save_accessible
    @updated_accessible = accessible
    return if visibility.blank?

    @updated_accessible.update(permitted_visibility_attributes)
  end

  def permission?(user)
    (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id)
  end

  def results_paginate(recs)
    @using_pagy ? recs : recs.paginate(page: page, per_page: per_page)
  end

  def results
    @results ||= begin
      handle_empty_filter!
      all_conditions = sql_conditions
      all_joins = get_joins(all_conditions)
      if @raw_query
        recs = model_class.where(all_conditions).joins(all_joins)
        recs = recs.group(@group_by).order(count_all: :desc) if @group_by
      else
        @preload_associations = [:requester] if @preload_associations.blank?
        recs = results_paginate(model_class.preload(@preload_associations)
        .order(order_clause).where(all_conditions).joins(all_joins))
        recs.wf_filter = self
      end
      recs
    end
  end

  def sql_conditions
    @sql_conditions  ||= begin

      if errors?
        all_sql_conditions = [" 1 = 2 "]
      else
        all_sql_conditions = [""]
        condition_at(0)
        0.upto(size - 1) do |index|
          condition = condition_at(index)
          handle_special_values(condition)
          sql_condition = condition.container.sql_condition

          unless sql_condition
            raise Wf::FilterException.new("Unsupported operator  for container #{condition.container.class.name}")
          end
          if all_sql_conditions[0].size > 0 #Nil check to avoid defining container for owner_id
            all_sql_conditions[0] << ( (match.to_sym == :any || (condition.container.values.include?("-2") && condition.container.class.name.split("::").last == "Nil") ) ? "  OR" : " AND ")
          end

          all_sql_conditions[0] << sql_condition[0]
          sql_condition[1..-1].each do |c|
            all_sql_conditions << c
          end
        end
      end
      all_sql_conditions
    end
  end

  def handle_special_values(condition)
    type = condition.key.to_s
    return if %w(requester_id ticket_id).exclude?(type)
    values = condition.container.value.split(','.freeze)
    if values.include?('0'.freeze)
      values.delete('0'.freeze)
      values << convert_special_values(type.to_sym)
    end
    values = parse_parent_ticket_display_id(values) if type == 'ticket_id'
    condition.container.values[0] = values.join(','.freeze)
  end

  def convert_special_values(type)
    case type
    when :requester_id
      User.current.id.to_s
    end
  end

  def parse_parent_ticket_display_id(human_display_ids)
    display_ids = []
    human_display_ids.each do |human_display_id|
      id_arr = human_display_id.split('SR-')
      if id_arr[1].present?
        display_ids << id_arr[1].to_i
      else
        display_ids << id_arr[0].to_i
      end
    end
    return ticket_id_by_display_id(display_ids)
  end

  def ticket_id_by_display_id(display_id)
    Account.current.tickets.where(display_id: display_id).ids
  end

  def self.deserialize_from_params(params)
    filter = Account.current.custom_onboarding_request_filters.new(params[:wf_model])
    filter.deserialize_from_params(params)
  end

  def deserialize_from_params(params)
    initialize_filter_params(params)
    self.model_class_name = params[:wf_model] if params[:wf_model]
    self.id   =  params[:wf_id].to_i  if params[:wf_id].present?
    self.name =  params[:filter_name].to_s.strip if params[:filter_name].present?
    @group_by = params[:group_by]
    @raw_query = params[:raw_query]
    @using_pagy = params[:pagy] || false
    action_hash = fetch_req_filter_conditions(params)
    self.query_hash = action_hash
    action_hash.each do |filter|
      add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
    end
    self.user_id = User.current.id
    return self
  end

  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page


    params[:data_hash] = self.query_hash
    params

  end

  def definition
    @definition ||= begin
      defs = {}
      field_operator_mapping = {}
      query_hash.each do |filter|
        field_operator_mapping[filter['condition']] = filter['operator']&.to_sym
      end

      # default fields
      Onboarding::ApiOnboardingConstants::DEFAULT_COLUMNS_KEYS_BY_TOKEN.each do |name,cont|
        defs[name.to_sym] = { get_op_list(cont).to_sym => cont  , :name => name, :container => cont,     
        :operator => get_op_list(cont) }
      end

      defs[:"onboarding_requests.id"] = ({:operator => :is_in,:is_in => :dropdown, :options => [], :name => "onboarding_requests.id", :container => :dropdown})
      defs
    end
  end

  def fetch_req_filter_conditions(params)
    if params[:data_hash].blank?
      default_filter_hash(params[:filter_name])
    else
      params[:data_hash].kind_of?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
    end
  end

  def default_filter_hash(filter_name)
    filter_name = filter_name.presence || 'my_open'
    default_filter = DEFAULT_FILTERS
    default_filter[filter_name.to_sym]
  end

  protected

  def access_restricted?
    accessible_record = @updated_accessible || accessible
    return unless accessible_record.model_changes.key?(:visibility) || accessible_record.model_changes.key?(:group_id)
    return unless accessible_record.only_me?

    @access_changes = { restricted_to_user_id: User.current.id }
    return true
  end

  def update_dashboard
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: @access_changes, filter_id: id,
    module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:onboarding]})
  end

  private

  def users_join
    " INNER JOIN users ON users.id = onboarding_requests.requester_id  and  users.account_id = onboarding_requests.account_id  "
  end

  def get_joins(all_conditions)
    all_joins = [""]
    all_joins[0].concat(users_join) if order.eql? "initiator"
    all_joins
  end

  def order_clause
    @order_clause ||= begin
      order_columns = order
      order_parts = order_columns.split('.')
      if order.eql? "initiator"
        { 'users.name' => order_type, 'users.string_uc02' => order_type }
      elsif order.eql? 'status'
        order_by_status
      else
        if order_parts.size > 1
          { "#{order_parts.first.camelcase.constantize.table_name}.#{order_parts.last}" => order_type }
        else
          { "#{model_class_name.constantize.table_name}.#{order_parts.first}" => order_type }
        end
      end
    end  
  end

  def order_by_status
    status_order = [1, 3, 4, 2]
    { Arel.sql("FIELD(#{model_class_name.constantize.table_name}.status, #{ActiveRecord::Base.send(:sanitize_sql_array, status_order.join(','))})") => order_type }
  end
end
