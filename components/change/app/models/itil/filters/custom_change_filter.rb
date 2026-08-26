class Itil::Filters::CustomChangeFilter < Itil::Filters::ItilFilter

  include Itil::ChangeConstants

  MODEL_NAME = "Itil::Change"

  DEFAULT_FILTERS = {
                     :my_open => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN},{ "condition" => "owner_id", "operator" => "is_in", "value" => "-1,0"}, deleted_condition(false), create_at_condition("six_months")],
                     :unassigned => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN},{ "condition" => "owner_id", "operator" => "is_not_provided", "value" => "-1"}, deleted_condition(false),create_at_condition("six_months")],
                     :release_requested => [{ "condition" => "status", "operator" => "is_in", "value" => "#{PENDING_RELEASE}"}, deleted_condition(false),create_at_condition("six_months")],
                     :closed => [{ "condition" => "status", "operator" => "is_in", "value" => CLOSED}, deleted_condition(false),create_at_condition("six_months")],
                     deleted: [deleted_condition(true), create_at_condition("six_months"), trashed_condition(false)],
                     :all => [deleted_condition(false),create_at_condition("six_months")]
                   }
  WS_DEFAULT_FILTERS = {
    my_open: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN}, { "condition" => "owner_id", "operator" => "is_in", "value" => "-1,0"}, deleted_condition(false), create_at_condition("six_months")],
    unassigned: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN}, { "condition" => "owner_id", "operator" => "is_not_provided", "value" => "-1"}, deleted_condition(false), create_at_condition("six_months")],
    release_requested: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => "#{PENDING_RELEASE}"}, deleted_condition(false), create_at_condition("six_months")],
    closed: [ws_filter_condition, { "condition" => "status", "operator" => "is_in", "value" => CLOSED}, deleted_condition(false), create_at_condition("six_months")],
    deleted: [ws_filter_condition, deleted_condition(true), create_at_condition("six_months"), trashed_condition(false)],
    all: [ws_filter_condition, deleted_condition(false), create_at_condition("six_months")]
  }

  # Can be cleaned up post change watcher GA
  MONITORED_BY_DEFAULT_FILTERS = {
    monitored_by: [watcher_condition, deleted_condition(false), create_at_condition('six_months')]
  }

  # Can be cleaned up post change watcher GA
  MONITORED_BY_WS_DEFAULT_FILTERS = {
    monitored_by: [ws_filter_condition, watcher_condition, deleted_condition(false), create_at_condition('six_months')]
  }

  DEFAULT_ES_COUNT_FILTERS = [:my_open, :unassigned, :release_requested, :closed, :monitored_by]
  
  def default_filter(filter_name, from_export = false)
     default_value = from_export ? :all : :my_open
     filter_name = filter_name.blank? ? default_value : filter_name.to_sym
     chn_default_filter = Itil::Filters::CustomChangeFilter.default_field_filters
     self.name = (chn_default_filter.key?(filter_name) ? filter_name : default_value).to_s
     chn_default_filter.fetch(filter_name, chn_default_filter[default_value])
     # Rails.logger.info "$$$$ -> 11 default filters value : #{test.inspect}"
  end

  def self.default_field_filters
    if Workspace.multi_workspace_mode?
      WS_DEFAULT_FILTERS.merge(MONITORED_BY_WS_DEFAULT_FILTERS)
    else
      DEFAULT_FILTERS.merge(MONITORED_BY_DEFAULT_FILTERS)
    end
  end

  def default_filter_for_es_search(filter_name)
    filter_name = filter_name.to_sym
    Time.use_zone(User.current.time_zone) do
      if DEFAULT_ES_COUNT_FILTERS.include?(filter_name)
        "#{DEFAULT_FILTERS_FOR_SEARCH[:not_deleted]} AND #{safe_send("#{filter_name}_filter")} AND #{created_months_ago(6)}"
      elsif filter_name.eql?(:deleted)
        "#{DEFAULT_FILTERS_FOR_SEARCH[:deleted]} AND #{created_months_ago(6)}"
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
        @preload_associations = [:change_state, :owner, :requester, :itil_module_status] if @preload_associations.blank? && !@adjacent_items_api
        # recs = model_class.preload([:change_state, :owner, :requester, :itil_module_status]).order(order_clause).where(sql_conditions).joins(all_joins)
        recs = results_paginate(model_class.preload(@preload_associations).order(order_clause).where(sql_conditions).joins(all_joins))
        recs.wf_filter = self
      end
      recs
    end
  end

  def self.deserialize_from_params(params)
    @group_by = params[:group_by]
    @raw_query = params[:raw_query]
    filter = Account.current.change_filters.new(params[:wf_model] || MODEL_NAME)
    filter.deserialize_from_params(params)
  end

  def deserialize_from_params(params)
    unless adjacent_items_api?(params)
      @preload_associations = [:change_body, :itil_module_status]
      if params[:include]
        @preload_associations << :responder_fetch_selected_only if params[:include].include?('agent')
        @preload_associations << { requester_only_fetch_name: :avatar } if params[:include].include?('requester')
        (params[:include] - %w(requester agent)).each { |assoc| @preload_associations << assoc.to_sym }
      end
    end
    super
  end

  def joins
    ["INNER JOIN itil_change_cust_fields ON itil_change_cust_fields.change_id = itil_changes.id and itil_change_cust_fields.account_id = itil_changes.account_id "]
  end

  def get_module_name
    :change
  end

  def definition
    super.tap do |defs|
      defs[:'cmdb_requests.item_id'] = ({ operator: :is_in, is_in: :numeric_delimited, options: [], name: '', container: :numeric_delimited })
    end
  end

  def get_joins(all_conditions)
    super(all_conditions).tap do |all_joins|
      all_joins.first.concat(asset_requests_join) if all_conditions.first.include?('cmdb_requests.item_id')
    end
  end

  def additional_data_joins
    %(LEFT JOIN itil_change_additional_data ON itil_changes.id = itil_change_additional_data.change_id AND itil_changes.account_id = itil_change_additional_data.account_id )
  end

  def monitor_ships_join
    "INNER JOIN itil_watchers ON itil_watchers.watchable_id = itil_changes.id AND itil_watchers.watchable_type = 'Itil::Change'"
  end

  protected

  def set_order(params)
    @order_type = Change::Filter::SORT_ORDER_FIELDS.map { |x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
    @current_context = params[:workspace_id].present? ? Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id].to_i] : Account.current
    sort_fields = Change::Filter.fetch_sort_options(@current_context)
    @order = sort_fields.include?(params[:wf_order]) ? params[:wf_order] : default_order
  end

  def wlm_options
    Account.current.workload_management_enabled? ? WLM_ORDERING_FIELDS : []
  end

  private

  def adjacent_items_api?(params)
    @adjacent_items_api = params[:only].eql?('adjacent_items')
  end

  def monitored_by_filter
    "watcher_ids:#{User.current.id}"
  end

  def my_open_filter
     "status: #{OPEN} AND (owner_id:0 or owner_id:#{User.current.id})"
  end

  def unassigned_filter
    "status: #{OPEN} AND owner_id:0"
  end

  def release_requested_filter
    "status: #{PENDING_RELEASE}"
  end

  def closed_filter
    "status: #{CLOSED}"
  end

  def asset_requests_join
    " INNER JOIN `cmdb_requests` ON
         `itil_changes`.`account_id` = `cmdb_requests`.`account_id` AND
         `itil_changes`.`id` = `cmdb_requests`.`requestable_id` AND
     `cmdb_requests`.`item_type` = #{Cmdb::Request::ITEM_TYPE[:cmdb_service]} AND `cmdb_requests`.`requestable_type` = 'Itil::Change' "
  end

  def filters_v2?
    true
  end
end
