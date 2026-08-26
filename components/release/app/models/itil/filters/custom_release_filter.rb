class Itil::Filters::CustomReleaseFilter < Itil::Filters::ItilFilter

  include Itil::ReleaseConstants

  MODEL_NAME = "Itil::Release"

  DEFAULT_FILTERS ={
                     :my_open => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN},{ "condition" => "owner_id", "operator" => "is_in", "value" => "-1,0"}, deleted_condition(false), create_at_condition("six_months")],
                     :unassigned => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN}, { "condition" => "owner_id", "operator" => "is_not_provided", "value" => "-1"}, deleted_condition(false), create_at_condition("six_months")],
                     :incomplete => [{ "condition" => "status", "operator" => "is_in", "value" => ("#{INCOMPLETE},#{OPEN},#{ONHOLD},#{INPROGRESS}")}, deleted_condition(false), create_at_condition("six_months")],
                     :completed => [{ "condition" => "status", "operator" => "is_in", "value" => COMPLETED}, deleted_condition(false), create_at_condition("six_months")],
                     :emergency => [{ "condition" => "release_type", "operator" => "is_in", "value" => TYPE_KEYS_BY_TOKEN[:emergency]}, deleted_condition(false), create_at_condition("six_months")],
                     deleted: [deleted_condition(true), create_at_condition("six_months"), trashed_condition(false)],
                     :all => [deleted_condition(false), create_at_condition("six_months")]
                   }

  WS_DEFAULT_FILTERS = {
                     my_open: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN}, { "condition" => "owner_id", "operator" => "is_in", "value" => "-1,0"}, deleted_condition(false), create_at_condition("six_months")],
                     unassigned: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN}, { "condition" => "owner_id", "operator" => "is_not_provided", "value" => "-1"}, deleted_condition(false), create_at_condition("six_months")],
                     incomplete: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => ("#{INCOMPLETE},#{OPEN},#{ONHOLD},#{INPROGRESS}")}, deleted_condition(false), create_at_condition("six_months")],
                     completed: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => COMPLETED}, deleted_condition(false), create_at_condition("six_months")],
                     emergency: [ws_filter_condition, { "condition" => "release_type", "operator" => "is_in", "value" => TYPE_KEYS_BY_TOKEN[:emergency]}, deleted_condition(false), create_at_condition("six_months")],
                     deleted: [ws_filter_condition, deleted_condition(true), create_at_condition("six_months"), trashed_condition(false)],
                     all: [ws_filter_condition, deleted_condition(false), create_at_condition("six_months")]
                   }

  # Can be cleaned up post release watcher GA
  MONITORED_BY_DEFAULT_FILTERS = {
    monitored_by: [watcher_condition, deleted_condition(false), create_at_condition('six_months')]
  }

  # Can be cleaned up post release watcher GA
  MONITORED_BY_WS_DEFAULT_FILTERS = {
    monitored_by: [ws_filter_condition, watcher_condition, deleted_condition(false), create_at_condition('six_months')]
  }

  DEFAULT_ES_FILTERS = [:my_open, :unassigned, :incomplete, :completed, :emergency, :monitored_by]

  def default_filter(filter_name, from_export = false)
     default_value = from_export ? :all : :my_open
     filter_name = filter_name.blank? ? default_value : filter_name.to_sym
     rel_default_filter = Itil::Filters::CustomReleaseFilter.default_field_filters
     self.name = (rel_default_filter.key?(filter_name) ? filter_name : default_value).to_s
     rel_default_filter.fetch(filter_name, rel_default_filter[default_value])
  end

  def self.default_field_filters
    Workspace.multi_workspace_mode? ? WS_DEFAULT_FILTERS.merge(MONITORED_BY_WS_DEFAULT_FILTERS) : DEFAULT_FILTERS.merge(MONITORED_BY_DEFAULT_FILTERS)
  end

  def default_filter_for_es_search(filter_name)
    filter_name = filter_name.to_sym
    Time.use_zone(User.current.time_zone) do
      if DEFAULT_ES_FILTERS.include?(filter_name)
        "#{DEFAULT_FILTERS_FOR_SEARCH[:not_deleted]} AND #{safe_send("#{filter_name}_filter")} AND #{created_months_ago(6)}"
      elsif filter_name.eql?(:deleted)
        DEFAULT_FILTERS_FOR_SEARCH[:deleted] 
      else
        "#{DEFAULT_FILTERS_FOR_SEARCH[:not_deleted]} AND #{created_months_ago(6)}"
      end
    end
  end

  def results
    @results ||= begin
      handle_empty_filter!
      all_joins = get_joins(sql_conditions)
      if @raw_query
        recs = model_class.where(sql_conditions).joins(all_joins)
        recs = recs.group(@group_by).order(count_all: :desc) if @group_by
      else
        @preload_associations = [:release_state, :owner, :requester, :itil_module_status] if @preload_associations.blank?
        recs = results_paginate(model_class.preload(@preload_associations).order(order_clause).where(sql_conditions).joins(all_joins))
        recs.wf_filter = self
      end
      recs
    end
  end

  def self.deserialize_from_params(params)
    @group_by = params[:group_by]
    @raw_query = params[:raw_query]
    filter = Account.current.release_filters.new(params[:wf_model] || MODEL_NAME)  
    filter.deserialize_from_params(params)
  end

  def deserialize_from_params(params)
    @preload_associations = [:release_body, :itil_module_status]
    if params[:include]
      @preload_associations << :responder_fetch_selected_only if params[:include].include?('agent')
      @preload_associations << { requester_only_fetch_name: :avatar } if params[:include].include?('requester')
      (params[:include] - %w(requester agent)).each { |assoc| @preload_associations << assoc.to_sym }
    end
    super
  end

  def joins
    ["INNER JOIN itil_release_cust_fields ON itil_release_cust_fields.release_id = itil_releases.id and  itil_release_cust_fields.account_id = itil_releases.account_id "]
  end

  def get_module_name
    :release
  end

  def additional_data_joins
    %(LEFT JOIN itil_release_additional_data ON itil_releases.id = itil_release_additional_data.release_id AND itil_releases.account_id = itil_release_additional_data.account_id )
  end

  def monitor_ships_join
    "INNER JOIN itil_watchers ON itil_watchers.watchable_id = itil_releases.id AND itil_watchers.watchable_type = 'Itil::Release'"
  end

  protected

  def set_order(params)
    @order_type = Release::Filter::SORT_ORDER_FIELDS.map { |x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
    @current_context = params[:workspace_id].present? ? Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id].to_i] : Account.current
    sort_fields = Release::Filter.fetch_sort_options(@current_context)
    @order = sort_fields.include?(params[:wf_order]) ? params[:wf_order] : default_order
  end

  def wlm_options
    Account.current.workload_management_enabled? ? WLM_ORDERING_FIELDS : []
  end

  private

  def monitored_by_filter
    "watcher_ids:#{User.current.id}"
  end

  def my_open_filter
     "status: #{OPEN} AND (owner_id:0 or owner_id:#{User.current.id})"
  end

  def unassigned_filter
    "status: #{OPEN} AND owner_id:0"
  end

  def incomplete_filter
    "(status: #{INCOMPLETE} OR status: #{OPEN} OR status: #{ONHOLD} OR status: #{INPROGRESS})"
  end

  def completed_filter
    "status: #{COMPLETED}"
  end

  def emergency_filter
    "release_type: #{TYPE_KEYS_BY_TOKEN[:emergency]}"
  end

end
