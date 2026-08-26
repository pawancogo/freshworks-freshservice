class Helpdesk::Filters::CustomTicketFilter < Wf::Filter
  include VisibilityAttributesConcern
  include Search::TicketSearch
  include ::Ticket::TicketField::TicketStatus
  include Cache::Memcache::Helpdesk::Filters::CustomTicketFilter
  include IndexOptimizer
  include WorkspaceMultiselectFilterAccessibleHelper
  # include Collaboration::TicketFilter
  
  has_many :dashboard_widgets, -> {
    where(module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket])
  }, class_name: 'Dashboard::Widget', foreign_key: 'filter_id'

  after_commit :update_dashboard, on: :update, if: -> {Account.current.custom_dashboard_enabled? && access_restricted?}

  before_destroy :update_dashboard, if: -> {Account.current.custom_dashboard_enabled?}
  
  concerned_with :es_ticket_filter
  include ::Helpdesk::Filters::CustomTicketFilter::EsTicketFilter

  delegate :on_hold_filter, :raised_by_me_filter, :ocs_responder_group_filter, to: :class

  MODEL_NAME = "Helpdesk::Ticket"
  HIDE_ML_PREDICTION = ['deleted','spam'].deep_freeze

  def self.deleted_condition(input)
    { "condition" => "deleted", "operator" => "is", "value" => input }
  end
  
  def self.spam_condition(input)
    { "condition" => "spam", "operator" => "is", "value" => input }
  end

  # added the 'ff_name' => 'default' in the below query hashes to differentiate the condition field type for example if it's default field or custom field
  # and when we pass the query hash to the lib ::Ticket::TicketFilterQueryHash & call the to_json method it will translate the 'ff_name' => 'default' to 'type' => 'default'
  # and if we call to_system_format method it will translate back to 'ff_name' => 'default'
  def self.unresolved_condition
    { "condition" => "status".freeze, "operator" => "is_in".freeze, "value" => 0, "ff_name" => "default" }
  end

  def self.on_hold_filter
    statuses = Helpdesk::TicketStatus.onhold_statuses(Account.current)
    statuses = ['-1'] if statuses.blank?
    filter_conditions = [{ "condition" => "status", "operator" => "is_in", "value" => statuses.join(','), "ff_name" => "default" },
      { "condition" => "spam", "operator" => "is", "value" => false, "ff_name" => "default" }, { "condition" => "deleted", "operator" => "is", "value" => false, "ff_name" => "default" }]
    filter_conditions << workspace_condition if Workspace.multi_workspace_mode?
    filter_conditions
  end

  def self.trashed_condition(input)
    { "condition" => 
      "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.trashed_column}", 
      "operator" => "is", "value" => input, "ff_name" => "default" }
  end

  def self.created_at_condition(input)
    { "condition" => "created_at", "operator" => "is_greater_than", "value" => input, "ff_name" => "default" }
  end

  def self.current_user_departments(params)
    (params[:department_id].present? && params[:department_id]) || User.current.department_users.pluck(:department_id).join(",")
  end

  def self.raised_by_me_filter
    [
      { 'condition' => 'requester_id', 'operator' => 'is_in', 'value' => User.current.id, 'ff_name' => 'default' },
      { 'condition' => 'spam', 'operator' => 'is', 'value' => false, 'ff_name' => 'default' },
      { 'condition' => 'deleted', 'operator' => 'is', 'value' => false, 'ff_name' => 'default' },
      { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => 'six_months', 'ff_name' => 'default' }
    ].tap do |conditions|
      conditions.unshift(workspace_condition) if Workspace.multi_workspace_mode?
    end
  end

  def self.agent_group_condition
    { 'condition' => 'agent_groups.user_id', 'operator' => 'is', 'value' => User.current.id }
  end

  def self.ocs_responder_group_filter
    [spam_condition(false), deleted_condition(false), agent_group_condition, created_at_condition("six_months")]
  end

  def self.workspace_condition
    { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s }
  end

  DEFAULT_FILTERS ={
    "spam" => [spam_condition(true), deleted_condition(false), created_at_condition("six_months")],
    "deleted" =>  [deleted_condition(true), trashed_condition(false), created_at_condition("six_months")],
    "overdue" =>  [{ "condition" => "due_by", "operator" => "due_by_op", "value" => TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due], "ff_name" => "default" }, spam_condition(false), deleted_condition(false) , created_at_condition("six_months")],
    "pending" => [{ "condition" => "status", "operator" => "is_in", "value" => PENDING, "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "open" => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "due_today" => [{ "condition" => "due_by", "operator" => "due_by_op", "value" => TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "new" => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, { "condition" => "responder_id", "operator" => "is_in", "value" => "-1", "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "monitored_by" => [{ "condition" => "helpdesk_subscriptions.user_id", "operator" => "is_in", "value" => "0", "ff_name" => "default" }, { "condition" => "helpdesk_subscriptions.share_type", "operator" => "is", "value" => Helpdesk::Subscription::TICKET_SHARED_TYPES[:watcher], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "new_and_my_open" => [{ "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, { "condition" => "responder_id", "operator" => "is_in", "value" => "-1,0", "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "unresolved" => [unresolved_condition, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "all_tickets" => [spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "incidents" => [{ "condition" => "ticket_type", "operator" => "is", "value" => "Incident", "ff_name" => "default" }, deleted_condition(false), spam_condition(false), created_at_condition("six_months")],
    "service_requests" => [{ "condition" => "ticket_type", "operator" => "is", "value" => "Service Request", "ff_name" => "default" }, deleted_condition(false), spam_condition(false), created_at_condition("six_months")],
    "major_incidents" => [{ "condition" => "ticket_type", "operator" => "is", "value" => TicketConstants::MAJOR_INCIDENT, "ff_name" => "default" }, deleted_condition(false), spam_condition(false), created_at_condition("six_months")],
    "alerts" => [{ "condition" => "ticket_type", "operator" => "is", "value" => "Alert", "ff_name" => "default" }, deleted_condition(false), spam_condition(false), created_at_condition("six_months")],
    "fr_overdue" =>  [{ "condition" => "frDueBy", "operator" => "due_by_op", "value" => TicketConstants::FR_DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "ml_predicted" => [{ "condition" => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}", "operator" => "contains", "value" => "show_predicted: true", "ff_name" => "default" }],
    "ticket_shared_with_me" => [{ "condition" => "helpdesk_subscriptions.user_id", "operator" => "is_in", "value" => "0", "ff_name" => "default" }, { "condition" => "helpdesk_subscriptions.share_type", "operator" => "is", "value" => Helpdesk::Subscription::TICKET_SHARED_TYPES[:sharer], "ff_name" => "default" }, spam_condition(false), deleted_condition(false)],
    "archived_tickets" => [created_at_condition("one_year")],
  }.deep_freeze

  DEFAULT_FILTERS_ESM = {
    "spam" => [spam_condition(true), deleted_condition(false), created_at_condition("six_months")],
    "deleted" =>  [deleted_condition(true), trashed_condition(false), created_at_condition("six_months")],
    "overdue" =>  [workspace_condition, { "condition" => "due_by", "operator" => "due_by_op", "value" => TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due], "ff_name" => "default" }, spam_condition(false), deleted_condition(false) , created_at_condition("six_months")],
    "pending" => [workspace_condition, { "condition" => "status", "operator" => "is_in", "value" => PENDING, "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "open" => [workspace_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "due_today" => [workspace_condition, { "condition" => "due_by", "operator" => "due_by_op", "value" => TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "new" => [workspace_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, { "condition" => "responder_id", "operator" => "is_in", "value" => "-1", "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "monitored_by" => [workspace_condition, { "condition" => "helpdesk_subscriptions.user_id", "operator" => "is_in", "value" => "0", "ff_name" => "default" }, { "condition" => "helpdesk_subscriptions.share_type", "operator" => "is", "value" => Helpdesk::Subscription::TICKET_SHARED_TYPES[:watcher], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "new_and_my_open" => [workspace_condition, { "condition" => "status", "operator" => "is_in", "value" => OPEN, "ff_name" => "default" }, { "condition" => "responder_id", "operator" => "is_in", "value" => "-1,0", "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "unresolved" => [workspace_condition, unresolved_condition, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "all_tickets" => [workspace_condition, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "alerts" => [workspace_condition, { "condition" => "ticket_type", "operator" => "is", "value" => "Alert", "ff_name" => "default" }, deleted_condition(false), spam_condition(false), created_at_condition("six_months")],
    "fr_overdue" =>  [workspace_condition, { "condition" => "frDueBy", "operator" => "due_by_op", "value" => TicketConstants::FR_DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due], "ff_name" => "default" }, spam_condition(false), deleted_condition(false), created_at_condition("six_months")],
    "ml_predicted" => [workspace_condition, { "condition" => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}", "operator" => "contains", "value" => "show_predicted: true", "ff_name" => "default" }],
    "ticket_shared_with_me" => [{ "condition" => "helpdesk_subscriptions.user_id", "operator" => "is_in", "value" => "0", "ff_name" => "default" }, { "condition" => "helpdesk_subscriptions.share_type", "operator" => "is", "value" => Helpdesk::Subscription::TICKET_SHARED_TYPES[:sharer], "ff_name" => "default" }, spam_condition(false), deleted_condition(false)],
    "archived_tickets" => [workspace_condition, created_at_condition("one_year")],
  }.deep_freeze
 
  after_create :create_accessible
  after_update :save_accessible

  after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
  after_commit :clear_cache, on: :update

  # Checks if the given user has permission to access this filter
  # Returns true if any accessible rule grants access to the user
  def has_permission?(user)
    user_workspace_ids = user.user_workspaces_exclude_global(:manage_tickets).map(&:display_id).to_set
    user_group_ids = user.agent_groups.pluck(:group_id).to_set

    accessibles.any? { |accessible| user_can_access?(accessible, user, user_workspace_ids, user_group_ids) }
  end
    
  def definition
     @definition ||= begin
      defs = {}
      field_operator_mapping = {}
      query_hash.each do |filter|
        field_operator_mapping[filter['condition']] = filter['operator']&.to_sym
      end

      # default fields
      TicketConstants::DEFAULT_COLUMNS_KEYS_BY_TOKEN.each do |name,cont|
        defs[name.to_sym] = { get_op_list(cont).to_sym => cont  , :name => name, :container => cont,     
        :operator => get_op_list(cont) }
      end

      # Default category & Custom dropdown fields
      category_cond = "OR helpdesk_ticket_fields.field_type = 'default_category'" if Account.current.features_included?(:default_category)
      lookup_cond = "OR helpdesk_ticket_fields.field_type = 'custom_lookup'"
      ff_custom_fields_cond = "(field_type in (#{TicketConstants::FF_CUSTOM_FIELDS.join(', ')}))"
      cond = "(#{ff_custom_fields_cond} #{category_cond} #{lookup_cond}) AND helpdesk_ticket_fields.parent_id IS NULL AND helpdesk_ticket_fields.deleted = 0"

      Helpdesk::TicketField.where(cond).includes(:nested_ticket_fields).each do |col|
        field_hash = { get_field_operator(col, field_operator_mapping).to_sym => get_container_from_field(col), name: col.label, container: get_container_from_field(col), operator: get_field_operator(col, field_operator_mapping), field_options: {} }
        field_hash[:field_options].merge!(date_only_field: col.date_only?) if col.field_type.eql?('custom_date')
        defs[get_id_from_field(col).to_sym] = field_hash
        col.nested_ticket_fields.each do |nested_col|
          defs[get_id_from_field(nested_col).to_sym] = { get_op_list('dropdown').to_sym => 'dropdown', name: nested_col.label, container: 'dropdown', operator: get_op_list('dropdown') }
        end if col.nested_field? || col.category_field?
      end

      ##### Some hack for default values
      defs["helpdesk_subscriptions.user_id".to_sym] = ({:operator => :is_in,:is_in => :dropdown, :options => [], :name => "helpdesk_subscriptions.user_id", :container => :dropdown})
      defs[:spam] = ({:operator => :is,:is => :boolean, :options => [], :name => :spam, :container => :boolean})
      defs[:deleted] = ({:operator => :is,:is => :boolean, :options => [], :name => :deleted, :container => :boolean})
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.trashed_column}"] = ({:operator => :is,:is => :boolean, :options => [], :name => :trashed, :container => :boolean})
      defs[:requester_id] = ({:operator => :is_in,:is_in => :dropdown, :options => [], :name => :requester_id, :container => :dropdown})  # Added for email based custom view, which will be used in integrations.
      defs[:"helpdesk_tickets.id"] = ({:operator => :is_in,:is_in => :dropdown, :options => [], :name => "helpdesk_tickets.id", :container => :dropdown})
      defs[:"helpdesk_ticket_states.resolved_at"] = ({:operator => :is_greater_than,:is_in => :resolved_at, :options => [], :name => "helpdesk_ticket_states.resolved_at", :container => :resolved_at})

      defs[:"itil_approvals.member_id = %s or itil_approvals.delegatee_id = %s"] = ({:operator => :is_in, :is_in => :custom_condition, :options => [], :name => "", :container => :custom_condition})
      defs[:"itil_approvals.approval_status"] = ({:operator => :is_in, :is_in => :dropdown, :options => [], :name => "itil_approvals.approval_status", :container => :dropdown})
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}"] = ({:operator => :contains,:contains => :text, :options => [], :name => "", :container => :text})
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.planned_start_date_column}"] = ({operator: :is_greater_than, is_greater_than: :time, options: [], name: "", container: :time})
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.planned_end_date_column}"] = ({operator: :is_greater_than, is_greater_than: :time, options: [], name: "", container: :time})
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.planned_column}"] = ({operator: :is, is: :boolean, options: [], name: "", container: :boolean})
      defs[:'cmdb_requests.item_id'] = ({operator: :is_in, is_in: :numeric_delimited, options: [], name: '', container: :numeric_delimited})
      defs[:"agent_groups.user_id"] = ({operator: :is, is: :list, options: [], name: :"agent_groups.user_id", container: :custom_condition})  # Added for OCS responder groups
      defs[:"helpdesk_subscriptions.share_type"] = ({operator: :is, is: :list, options: [], name: :"helpdesk_subscriptions.share_type", container: :numeric})
      defs[:workspace_id] = ({ is_in: :dropdown, name: :workspace_id, container: :dropdown, operator: :is }) if Workspace.multi_workspace_mode?
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.created_by}"] = ({operator: :is_in, is_in: :dropdown, options: [], name: :created_by, container: :dropdown}) if Account.current.created_by_field?
      defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}"] = ({ is_provided: :nil, is_not_provided: :nil , options: [], name: 'helpdesk_schema_less_tickets.status_page_ref_id', container: :nil})
      defs[:"post_incident_reports.ticket_id"] = ({ is_provided: :nil, is_not_provided: :nil , options: [], name: 'post_incident_reports.ticket_id', container: :nil})
      defs[:"xla_details.xla_score"] = ({ operator: :is, is: :numeric, is_not: :numeric, is_greater_than_or_equal: :numeric, is_less_than_or_equal: :numeric, options: [], name: 'xla_details.xla_score', container: :numeric })
      defs[:"xla_details.xla_score_level"] = ({ operator: :is_in, is_in: :numeric_delimited, is_not_in: :numeric_delimited, options: [], name: 'xla_details.xla_score_level', container: :numeric_delimited })
      defs
    end
  end
  
  def default_order
    'created_at'
  end

  def order_type
    @order_type ||= (data && data[:wf_order_type]) ? data[:wf_order_type] : default_order_type
  end

  def order
    @order ||= (data && data[:wf_order]) ? data[:wf_order] : default_order
  end

  def self.default_filter
    Workspace.multi_workspace_mode? ? DEFAULT_FILTERS_ESM : DEFAULT_FILTERS
  end

  def default_filter(filter_name, from_export = false)
    default_value = from_export ? "all_tickets" : "new_and_my_open"
    filter_name = filter_name.blank? ? default_value : filter_name
    #adding on_hold, requested_by as these are handled separately
    default_filter = self.class.default_filter
    self.name = (default_filter.key?(filter_name) || %w(on_hold requested_by_me can_respond_to).include?(filter_name)) ? filter_name : default_value
    self.class.get_query_hash(filter_name) || default_filter[default_value]
  end

  def self.get_query_hash(filter_name)
    case filter_name
    when 'on_hold'
      on_hold_filter
    when 'requested_by_me'
      raised_by_me_filter
    when 'can_respond_to'
      ocs_responder_group_filter
    else
      default_filter = self.default_filter
      default_filter[filter_name]
    end
  end

  def self.deserialize_from_params(params)
    filter = Account.current.ticket_filters.new(params[:wf_model])
    filter.deserialize_from_params(params)
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def deserialize_from_params(params)
    @conditions = []
    @match                = :and
    @key                  = params[:wf_key]         || self.id.to_s
    self.model_class_name = params[:wf_model]       if params[:wf_model]
    @per_page             = params[:wf_per_page]    || default_per_page
    @page                 = params[:page]           || 1
    @without_pagination   = params[:without_pagination]         if params[:without_pagination]
    @filter_fields_to_select   = params[:select_fields]         if params[:select_fields]
    @html_format = params[:html_format] || false
    @select_only = params[:select_only]
    @group_by = params[:group_by]
    @raw_query = params[:raw_query]
    @using_pagy = params[:pagy] || false
    @custom_sort = params[:custom_sort]
    @preload_associations = if params[:board_preload_associations]
      [:ticket_states]
    else
      # ESM Todo: Need to revist and analyse whether all association has to be preloaded
      [{ flexifield: {flexifield_def: {flexifield_def_entries: :ticket_field}}}, {workspace: :flexifield_def_entries}, :ticket_states]
    end
    @preload_associations << :ticket_additional_data if !params[:board_preload_associations]
    @preload_associations << :non_filterable_data if !params[:board_preload_associations]
    if params[:include]
      @preload_associations << :responder_fetch_selected_only if params[:include].include?('responder')
      # board view doesn't require requester avatar
      @preload_associations << (params[:board_preload_associations] ? :requester_only_fetch_name : { requester_only_fetch_name: :avatar }) if params[:include].include?('requester')
      # handling stats case for backward compatibilty with existing private/public ticket index api options
      @preload_associations << {schema_less_ticket: :created_by_details} if Account.current.created_by_field?
      @preload_associations << :xla_detail if params[:include].include?('xla_score') && Account.current.itsm_ticket_xla_policy?
      (params[:include] - %w(stats requester responder skill xla_score)).each { |assoc| @preload_associations << assoc.to_sym }
    end

    @order_type = ::Ticket::TicketsFilter::SORT_ORDER_FIELDS.map { |x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
    @current_context = params[:workspace_id].present? ? Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id].to_i] : Account.current
    sort_fields = ::Ticket::TicketsFilter.fetch_sort_options(@current_context)
    @order = sort_fields.include?(params[:wf_order]) ? params[:wf_order] : default_order
    self.id   =  params[:wf_id].to_i unless params[:wf_id].blank?
    self.name =  params[:filter_name].to_s.strip unless params[:filter_name].blank?
    @fields = []
    unless params[:wf_export_fields].blank?
      params[:wf_export_fields].split(",").each do |fld|
        @fields << fld.to_sym
      end
    end

    if params[:wf_export_format].blank?
      @format = :html
    else
      @format = params[:wf_export_format].to_sym
    end
    action_hash = []

    if params[:advanced_data_hash].present?
      params[:advanced_data_hash][:all] = params[:advanced_data_hash][:all].presence || []
      params[:advanced_data_hash][:all].push({ 'condition' => 'spam', 'operator' => 'is', 'value' => false })
      params[:advanced_data_hash][:all].push({ 'condition' => 'deleted', 'operator' => 'is', 'value' => false })
      action_hash = params[:advanced_data_hash][:all]
      action_hash = action_hash + params[:advanced_data_hash][:any] if params[:advanced_data_hash][:any].present?
      self.advanced_query_hash = params[:advanced_data_hash]
    else
      if params[:data_hash].present?
        action_hash = params[:data_hash]
        action_hash = ActiveSupport::JSON.decode params[:data_hash] if !params[:data_hash].kind_of?(Array)
      end
      #### Very bad condition need to change -- error prone
      if !params[:filter_name].eql?("spam") and !params[:filter_name].eql?("deleted") and !params[:filter_name].eql?("archived_tickets")
        action_hash.push({ "condition" => "spam", "operator" => "is", "value" => false})
        action_hash.push({ "condition" => "deleted", "operator" => "is", "value" => false})
      end
      action_hash = default_filter(params[:filter_name], !!params[:export_fields])  if params[:data_hash].blank?
      self.query_hash = action_hash
      transform_schemaless_planned_attributes
    end
    ws_id = params[:workspace_id]
    if ws_id.blank?
      matching_filter = action_hash&.find { |filter| filter["condition"] == "workspace_id" }
      ws_id = matching_filter["value"] if matching_filter.present?
    end

    action_hash.each do |filter|
      filter = transform_xla_condition(filter)
      add_condition(filter["condition"], filter["operator"].to_sym, filter["value"]) unless filter["value"].nil? || Workspace.current_workspace(ws_id).memoized_archived_ticket_fields.key?(filter['ff_name'])
    end

    add_requester_conditions(params)
    add_tag_filter(params)
    add_responder_group_conditions(params)

    if params[:wf_submitted] == 'true'
      validate!
    end

    return self
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  # Transforms a single xla filter condition for DB queries.
  # - xla_score: remaps condition to xla_details.xla_score (joined table)
  # - xla_score_level: converts level names ('poor') to tinyint enum values (0)
  #   and queries xla_details.xla_score_level directly.
  def transform_xla_condition(filter)
    condition = filter['condition']

    if condition == 'xla_score'
      filter.merge('condition' => 'xla_details.xla_score')
    elsif condition == 'xla_score_level'
      values = filter['value'].is_a?(String) ? filter['value'].split(',') : filter['value']
      int_values = values.filter_map { |v| ::XlaConstants::SCORE_LEVEL_ENUM[v.to_sym]&.to_s }
      filter.merge('condition' => 'xla_details.xla_score_level', 'value' => int_values.join(','))
    else
      filter
    end
  end

  def asset_id_by(display_id)
    Cmdb::ConfigItem.where(display_id: display_id).ids
  end

  def transform_schemaless_planned_attributes
    planned_attributes = %w( planned_start_date planned_end_date planned )
    query_hash.each do |condition_details|
      condition_details["condition"] = "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.send("#{condition_details["condition"]}_column")}" if condition_details["condition"].in?(planned_attributes)
    end
    query_hash
  end

  def add_requester_conditions(params)
    add_condition("requester_id", :is_in, params[:requester_id]) unless params[:requester_id].blank?
    add_condition(TicketConstants::DEPARTMENT_ID_COLUMN, :is_in, params[:department_id]) unless params[:department_id].blank?
  end

  def add_tag_filter(params)
  add_condition("helpdesk_tags.id", :is_in, params[:tag_id]) unless params[:tag_id].blank?
  end

  # explicitly added condition to serve filtering of data from right section filter for properties
  def add_responder_group_conditions(params)
    return unless params[:filter_name].eql?('can_respond_to')
    add_condition('agent_groups.user_id', :is, User.current.id)
  end

  def ticket_select
    "helpdesk_tickets.id,helpdesk_tickets.subject,helpdesk_tickets.requester_id,helpdesk_tickets.responder_id,
     helpdesk_tickets.status,helpdesk_tickets.priority,helpdesk_tickets.due_by,helpdesk_tickets.display_id,
     helpdesk_tickets.frDueBy,helpdesk_tickets.source,helpdesk_tickets.group_id,helpdesk_tickets.isescalated,
     helpdesk_tickets.ticket_type,helpdesk_tickets.email_config_id,helpdesk_tickets.workspace_id"
  end
  
  def sql_conditions(params = {})
    @sql_conditions  ||= begin
      if errors? 
        all_sql_conditions = [" 1 = 2 "] 
      else
        all_sql_conditions = [""]
        condition_at(0)
        0.upto(size - 1) do |index|
          condition = condition_at(index)
          handle_special_values(condition, params)

          sql_condition = condition.container.sql_condition
          
          unless sql_condition
            raise Wf::FilterException.new("Unsupported operator  for container #{condition.container.class.name}")
          end
          if all_sql_conditions[0].size > 0
            all_sql_conditions[0] << ( match.to_sym == :any ? "  OR" : " AND ")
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
  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page
    
    revert_schemaless_planned_date_conditions
    params[:data_hash] = self.query_hash
    params[:advanced_data_hash] = advanced_query_hash
    params
  
  end

  def results
    db_type = order.to_sym.eql?(:requester_responded_at) ? :run_on_replica : :run_on_primary
    Sharding.send(db_type) do
      @results ||= begin
        handle_empty_filter!
        all_conditions = sql_conditions
        all_joins = get_joins(sql_conditions)
        all_joins[0].concat(states_join) if all_conditions[0].include?("helpdesk_ticket_states")

        if Account.current.force_index? # select optimized index for flag enabled accounts
          # Current scope holds privilege conditions for the group and agent scoped agents as a string.
          # For normal agent current scope holds, Account id bind param details
          priv_cond = model_class.current_scope.where_clause.safe_send(:predicates).select { |x| x.is_a?(String) }.join(" ")
          where_columns = get_columns_of_where("#{all_conditions[0]} #{priv_cond}", model_class.table_name)
          suggested_index = find_optimized_index(model_class.table_name, account_id, where_columns, order) unless where_columns.blank?
        end

        if @without_pagination
          if suggested_index
            return model_class.select(@filter_fields_to_select).use_index(suggested_index).where(all_conditions).joins(all_joins)
              .limit(per_page).offset((page - 1) * per_page).order(order_clause)
          else
            return model_class.select(@filter_fields_to_select).where(all_conditions).joins(all_joins)
              .limit(per_page).offset((page - 1) * per_page).order(order_clause)
          end
        end
        
        select_str = if @html_format
                       ticket_select
                     elsif all_conditions.first&.include?('cmdb_requests.item_id')
                       'DISTINCT helpdesk_tickets.*'
                     else
                       'helpdesk_tickets.*'
        end
        select_str = @select_only.present? ? @select_only : select_str
        select_str = "DISTINCT(helpdesk_tickets.id) as 'unique_id' , #{select_str}" if all_conditions[0].include?("helpdesk_tags.name")

        if @raw_query
          if suggested_index
            recs = model_class.use_index(suggested_index).where(all_conditions).joins(all_joins)
          else
            recs = model_class.where(all_conditions).joins(all_joins)
          end
          #count_all will be apended as alias, for count(*) by rails
          recs = recs.group(@group_by).order(count_all: :desc) if @group_by
        else
          @preload_associations = [:ticket_states, :ticket_status, :responder, :requester_only_fetch_name] if @preload_associations.blank?
          if suggested_index
            recs = model_class.select(select_str).use_index(suggested_index).where(all_conditions).joins(all_joins).preload(@preload_associations)
          else
            recs = model_class.select(select_str).where(all_conditions).joins(all_joins).preload(@preload_associations)
          end
          recs = @custom_sort ? recs.order(Arel.sql(@custom_sort)).order(order_clause) : recs.order(order_clause)
          recs = recs.paginate(page: ((page.to_i < 1) ? 1 : page), per_page: per_page, total_entries: count_without_query) unless @using_pagy
          recs.wf_filter = self
        end
        recs
      end
    end
  end

  def count_without_query
    # ActiveRecord::Base.connection.select_values('SELECT FOUND_ROWS() AS "TOTAL_ROWS"').pop
    per_page.to_f*page.to_f+1
  end
  
  def get_joins(all_conditions)
    all_joins = [""]
    all_joins = joins if all_conditions[0].include?("flexifields") || (@group_by && @group_by.include?('flexifields'))
    all_joins[0].concat(ticket_additional_data) if all_conditions[0].include?('helpdesk_ticket_additional_data') || (@group_by && @group_by.include?('helpdesk_ticket_additional_data'))
    all_joins[0].concat(monitor_ships_join) if all_conditions[0].include?("helpdesk_subscriptions.user_id") # same join used for tickets shared with me filter
    all_joins[0].concat(schema_less_join) if include_schema_less_join(all_conditions)
    
    all_joins[0].concat(tags_join) if all_conditions[0].include?("helpdesk_tags.name")
    all_joins[0].concat(statues_join) if all_conditions[0].include?("helpdesk_ticket_statuses")
    all_joins[0].concat(asset_requests_join) if all_conditions[0].include?('cmdb_requests')
    
    all_joins[0].concat(states_join) if order.eql? "requester_responded_at"
    all_joins[0].concat(itil_approvals_join) if all_conditions[0].include?("itil_approvals")
    all_joins[0].concat(responder_group_join) if name.eql?('can_respond_to')
    all_joins[0].concat(post_incident_reports_join) if all_conditions[0].include?("post_incident_reports.ticket_id")
    all_joins[0].concat(xla_details_join) if include_xla_details_join(all_conditions)
    all_joins
  end

  def include_schema_less_join(all_conditions)
    all_conditions[0].include?("helpdesk_schema_less_tickets.boolean_tc02") || all_conditions[0].include?("helpdesk_schema_less_tickets.text_tc04") || all_conditions[0].include?("helpdesk_schema_less_tickets.datetime_tc02") || all_conditions[0].include?("helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.created_by}") ||
    all_conditions[0].include?("helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}") || all_conditions[0].include?("helpdesk_schema_less_tickets.datetime_tc03") || all_conditions[0].include?("helpdesk_schema_less_tickets.boolean_tc04") || order.in?(%w(planned_start_date planned_end_date))
  end

  def statues_join
    "INNER JOIN helpdesk_ticket_statuses ON 
          helpdesk_tickets.account_id = helpdesk_ticket_statuses.account_id AND 
          helpdesk_tickets.status = helpdesk_ticket_statuses.status_id"
  end

  def post_incident_reports_join
    " LEFT JOIN post_incident_reports ON helpdesk_tickets.id = post_incident_reports.ticket_id
                                      AND helpdesk_tickets.account_id = post_incident_reports.account_id "
  end

  def schema_less_join
    " INNER JOIN helpdesk_schema_less_tickets ON helpdesk_tickets.id = helpdesk_schema_less_tickets.ticket_id 
                                      AND helpdesk_tickets.account_id = helpdesk_schema_less_tickets.account_id "
  end

  def tags_join
    " INNER JOIN `helpdesk_tag_uses` ON (`helpdesk_tickets`.`id` = `helpdesk_tag_uses`.`taggable_id` 
        AND `helpdesk_tag_uses`.`taggable_type` = 'Helpdesk::Ticket'
        AND `helpdesk_tag_uses`.`account_id` = `helpdesk_tickets`.`account_id`) 
      INNER JOIN `helpdesk_tags` ON (`helpdesk_tags`.`id` = `helpdesk_tag_uses`.`tag_id`
        AND `helpdesk_tags`.`account_id` = `helpdesk_tickets`.`account_id`) "
  end

  def asset_requests_join
    # For selecting all tickets associated to set of asset_ids when asset_id is provided as a filter condition.
    " INNER JOIN `cmdb_requests` ON
        `helpdesk_tickets`.`account_id` = `cmdb_requests`.`account_id` AND
        `helpdesk_tickets`.`id` = `cmdb_requests`.`requestable_id` AND
    `cmdb_requests`.`item_type` = #{Cmdb::Request::ITEM_TYPE[:cmdb_service]} AND `cmdb_requests`.`requestable_type` = 'Helpdesk::Ticket' "
  end

 def monitor_ships_join
   " INNER JOIN helpdesk_subscriptions ON helpdesk_subscriptions.ticket_id = helpdesk_tickets.id "
 end
 
 def users_join
   " INNER JOIN users ON users.id = helpdesk_tickets.requester_id  and  users.account_id = helpdesk_tickets.account_id  "
 end

 def states_join
  " INNER JOIN helpdesk_ticket_states on helpdesk_ticket_states.ticket_id = helpdesk_tickets.id 
    AND helpdesk_ticket_states.account_id = helpdesk_tickets.account_id "
 end

  def requested_items_join
    " INNER JOIN catalog_requested_items ON catalog_requested_items.service_request_id = helpdesk_tickets.id  and  catalog_requested_items.account_id = helpdesk_tickets.account_id  "
  end
  
  def joins
    ["INNER JOIN flexifields ON flexifields.flexifield_set_id = helpdesk_tickets.id and  flexifields.account_id = helpdesk_tickets.account_id "]
  end

  def order_field
    "helpdesk_tickets.#{@order}"    
  end

  def ticket_additional_data
    " LEFT JOIN helpdesk_ticket_additional_data on helpdesk_ticket_additional_data.ticket_id = helpdesk_tickets.id
    AND helpdesk_ticket_additional_data.account_id = helpdesk_tickets.account_id "
  end

  def responder_group_join
    "INNER JOIN helpdesk_ticket_responders ON helpdesk_ticket_responders.account_id = helpdesk_tickets.account_id AND helpdesk_ticket_responders.ticket_id = helpdesk_tickets.id
     INNER JOIN agent_groups ON agent_groups.account_id = helpdesk_ticket_responders.account_id AND helpdesk_ticket_responders.object_id = agent_groups.group_id".freeze
  end

  def xla_details_join
    " LEFT JOIN xla_details ON xla_details.xla_entity_id = helpdesk_tickets.id
      AND xla_details.xla_entity_type = 'Helpdesk::Ticket'
      AND xla_details.account_id = helpdesk_tickets.account_id "
  end

  def include_xla_details_join(all_conditions)
    all_conditions[0].include?('xla_details') || order.eql?('xla_score')
  end

  def order_clause
    @order_clause ||= begin
      order_columns = order
      #order_columns = "id" if "created_at".eql?(order_columns) #Removing to check if the performace hit was because of 
                                                                # this causing mysql to use id index instead of account_id index
      order_parts = order_columns.split('.')
      
      if order.eql? "requester_responded_at"
        { "if(helpdesk_ticket_states.#{order} IS NULL, helpdesk_tickets.created_at, helpdesk_ticket_states.#{order})" => order_type }
      elsif @order.in?(%w(planned_start_date planned_end_date))
        { "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.send("#{@order}_column")}" => @order_type }
      elsif @order.eql?('xla_score')
        { 'xla_details.xla_score' => @order_type }
      else
        if order_parts.size > 1
          { "#{order_parts.first.camelcase.constantize.table_name}.#{order_parts.last}" => order_type }
        else
          { "#{model_class_name.constantize.table_name}.#{order_parts.first}" => order_type }
        end
      end
    end  
  end
  
  def previous_ticket_sql(ticket, account, user)   
    order_field_value = ticket.send(@order)
    order_field_value =  order_field_value.to_formatted_s(:db) if order_field_value.kind_of?(Time)
    cond_operator = (@order_type == "desc") ? ">" : "<"

    prev_cond = " AND ((#{order_field} = '#{order_field_value}' AND helpdesk_tickets.id < #{ticket.send("id")} ) OR (#{order_field} #{cond_operator} '#{order_field_value}')) " << permissible_conditions(ticket, account, user)    
    
    previous_sql_query = "SELECT helpdesk_tickets.id, helpdesk_tickets.display_id, 'previous' from helpdesk_tickets INNER JOIN flexifields ON flexifields.flexifield_set_id = helpdesk_tickets.id WHERE  #{sql_conditions} "
    
    previous_sql_query << prev_cond << " ORDER BY " << reverse_order_clause << " LIMIT 1"
  end
  
  def next_ticket_sql(ticket, account, user)
    order_field_value = ticket.send(@order)
    order_field_value =  order_field_value.to_formatted_s(:db) if order_field_value.kind_of?(Time)
    cond_operator = (@order_type == "desc") ? "<" : ">"
    
    next_cond = "AND ((#{order_field} = '#{order_field_value}' AND helpdesk_tickets.id > #{ticket.send("id")} )  OR (#{order_field} #{cond_operator} '#{order_field_value}')) " << permissible_conditions(ticket, account, user) 
    next_sql_query = "SELECT helpdesk_tickets.id, helpdesk_tickets.display_id, 'next' from helpdesk_tickets INNER JOIN flexifields ON flexifields.flexifield_set_id = helpdesk_tickets.id WHERE  #{sql_conditions} "
    
    next_sql_query << next_cond << " ORDER BY " << order_clause << " LIMIT 1"
  end
  
  def adjacent_tickets(ticket, account, user)
    handle_empty_filter!   
    tickets = ActiveRecord::Base.connection().execute("(#{previous_ticket_sql(ticket, account, user)}) UNION ALL (#{next_ticket_sql(ticket, account, user)})")   
  end
  
  def permissible_conditions(ticket, account, user)    
    return (" AND (helpdesk_tickets.account_id = #{account.id}) " << ticket.agent_permission_condition(user))   
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  private

  # Determines if a user can access based on a specific accessible rule
  def user_can_access?(accessible, user, user_workspace_ids, user_group_ids)
    return true if accessible.all_agents?
    return true if accessible_for_current_user?(accessible, user)
    return true if accessible_for_user_group?(accessible, user_group_ids)
    return true if accessible_for_workspace_agents?(accessible, user_workspace_ids)
    return true if accessible_for_multi_workspace_agents?(accessible, user_workspace_ids)

    false
  end

  def revert_schemaless_planned_date_conditions
    planned_date_attributes = { 'helpdesk_schema_less_tickets.datetime_tc02' => 'planned_start_date', 'helpdesk_schema_less_tickets.datetime_tc03' => 'planned_end_date' }
    query_hash.each do |condition_details|
      condition_details["condition"] = planned_date_attributes[condition_details["condition"]] if condition_details["condition"].in?(planned_date_attributes.keys)
    end
    query_hash
  end

  def condition_type(condition)
    key = condition.key.to_s
    case
    when key.include?("responder_id".freeze), key.include?("helpdesk_subscriptions.user_id".freeze), key.include?("helpdesk_schema_less_tickets.created_by".freeze)
      :user
    when key.include?("group_id".freeze)
      :group
    when key.include?("status".freeze)
      :status
    when key.include?('item_id'.freeze)
      :asset_display_id
    when key.include?('workspace_id'.freeze)
      :workspace_id
    end
  end

  def handle_special_values(condition, params)
    type = condition_type(condition)
    return unless type

    values = condition.container.value.split(",".freeze)
    if values.include?("0".freeze)
      values.delete("0".freeze)
      values << convert_special_values(type)
    end
    values = handle_workspace_condition(params[:workspace_ids] || values) if type == :workspace_id
    values = asset_id_by(values) if type == :asset_display_id
    condition.container.values[0] = values.join(",".freeze)
  end

  def convert_special_values(type)
    case type
    when :user
      User.current.id.to_s
    when :group
      ids = User.current.agent_groups.pluck(:group_id)
      ids.blank? ? ["-2".freeze] : ids
    when :status
      Helpdesk::TicketStatus::unresolved_statuses(Account.current)
    end
  end

  def itil_approvals_join
    " INNER JOIN itil_approvals on itil_approvals.approvable_id = helpdesk_tickets.id and itil_approvals.approvable_type = 'Helpdesk::Ticket' 
      and itil_approvals.account_id = helpdesk_tickets.account_id"
  end

  def access_restricted?
    accessible_record = @updated_accessible || accessible
    return unless accessible_record.model_changes.key?(:visibility) || \
      accessible_record.model_changes.key?(:group_id)

    if accessible_record.only_me?
      @access_changes = { restricted_to_user_id: User.current.id }
      return true
    end

    return unless accessible_record.group_agents?

    @access_changes = { restricted_to_group_id: accessible_record.group_id }
    true
  end

  def update_dashboard
      SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: @access_changes, filter_id: id,
      module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket]})
  end

  def handle_workspace_condition(values)
    return values unless values.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
    if User.current.customer?
      Account.current.workspaces_from_cache.visible.active_workspaces.map(&:display_id)
    else
      User.current.user_workspaces_exclude_global(:manage_tickets).map(&:display_id) # todo: Naren - handle draft ws
    end
  end
end
