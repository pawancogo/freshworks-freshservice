# frozen_string_literal: true

module Dashboard::Search::QueryHelper
  # For search service count cluster migration. This file is used for filter params to FQL Strings.

  include Dashboard::Search::FqlHelper

  # Field mapping used to transform to search service field
  COLUMN_MAPPING = {
      'helpdesk_schema_less_tickets.boolean_tc02': 'trashed',
      'helpdesk_schema_less_tickets.long_tc06': 'created_by',
      'department_id_value': 'department_id',
      'helpdesk_tags.id':  'tag_ids',
      'helpdesk_tags.name': 'tag',
      'agent_groups.user_id': 'responder_filter',
      'helpdesk_subscriptions.share_type': 'share_type_filter',
      "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}": 'ml_predicted_filter',
      'itil_watchers.user_id': 'watcher_ids',
      'ticket_type': 'type',
      'association_type': 'ticket_category',
      'cmdb_requests.item_id': 'impacted_services',
      'due_by_date': 'due_by',
      'fr_due_by_date': 'frDueBy',
      "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}": 'status_page_ref_id',
    }.deep_freeze

  MATCH_CONDITION_MAPPING = {
    'all' => 'AND',
    'any' => 'OR'
  }

  STRING_FIELDS = %w[tag category sub_category item_category taskable_type tag_names].deep_freeze
  FIELDS_SKIP_ENCODING = %w[created_at inprogress_at planned_end_date planned_start_date due_by frDueBy closed_date resolved_date updated_at completed_date due_date].deep_freeze
  NON_CUSTOMISABLE_DATE_FIELDS = %w[due_by frDueBy due_date].deep_freeze
  CUSTOM_TABLE_NAMES = %w[flexifields itil_problem_cust_fields itil_change_cust_fields itil_release_cust_fields helpdesk_ticket_additional_data itil_change_additional_data itil_problem_additional_data itil_release_additional_data itil_task_field_data].deep_freeze
  FIELDS_NOT_IN_SEARCH = %w[planned_end_date planned_start_date].deep_freeze
  WLM_PLANNING_FIELDS_MODULES = %w[ticket problem task]
  NULL_VALUE_FIELDS = %w[department_id group_id owner_id responder_id].deep_freeze
  FRESHQUERY_TRANSFORM_FIELDS = { 'tag' => 'tag_names', 'type' => 'ticket_type_id', 'post_incident_reports.ticket_id' => 'post_incident_report_display_id' }.deep_freeze
  MODULE_SPECIFIC_FIELD = "group_id"
  CHANGE_FIELDS_SKIP = %w(maintenance_window cab_meeting blackout_window itil_changes).freeze

  NOT_ANALYZED_COLUMNS = { type: "ticket_type", category: "category" }.deep_freeze

  SINGLE_QUOTE = '#&$!SinQuo'
  DOUBLE_QUOTE = '#&$!DouQuo'
  BACK_SLASH = '#&$!BacSla'

  MONTHS_NUMERIC_MAPPING = {
    one_year:           12,
    one_and_half_year:  18,
    two_years:          24,
    three_years:        36
  }

  NUMBER_DECIMAL_STARTS_WITH = %w(ff_int ff_decimal gf_int gf_decimal long_ch decimal_ch gf_long).freeze

  # WF Filter conditions is convert into FQL Format for search service
  def transform_fields(wf_conditions, module_name, ticket_search_doc = false)
    set_instance_variables(module_name, ticket_search_doc)
    module_name = 'task' if Account.current.itsm_task_search? && @module_name.eql?('task')
    conditions = []
    matching_filter = wf_conditions&.find { |filter| filter['condition'] == 'workspace_id' }
    ws_cond_value = matching_filter["value"] if matching_filter.present?
    wf_conditions.each do |field|
      # share_type condition is removed as it is not necessary. Will be used when filters are supported for shared_with_me ticket view
      next if fields_not_in_search?(field['condition'], module_name) && WLM_PLANNING_FIELDS_MODULES.include?(module_name)
      next if skip_field_condition?(module_name, ws_cond_value, field)
      # skip trashed condition for release search fql query.
      next if %w(release).include?(module_name) && field['condition'].eql?('trashed')
      field_hash = {}
      field['value'] = field['value'].map { |v| v['id'] }.join(',') if field['condition']&.starts_with?('itil_change_additional_data') && field['condition']&.include?('lf_bigint_')
      field_hash[:cond_field] = (COLUMN_MAPPING[field['condition'].to_sym].presence || field['condition'])
      field_hash[:date_time_field] = field_hash[:cond_field].include?('datetime_') || (field_hash[:cond_field].include?('ff_date') || field_hash[:cond_field].include?('gf_date')) || field_hash[:cond_field].include?('cf_date')
      field_hash[:field_values] = get_field_values(field, field_hash)
      field_hash[:operator] = field['operator']
      if module_filters_v2?(module_name) && lookup_or_multi_field?(field)
        advanced_lookup_multi_conditions(field, field_hash)
      elsif field.dig('datasource').present? || ((field['condition']&.starts_with?('helpdesk_ticket_additional_data') || field['condition']&.starts_with?('itil_change_additional_data')) && field['condition']&.include?('lf_bigint_'))
        lookup_condition(field, field_hash)
      end
      field_conditions = module_filters_v2?(module_name) ? get_basic_field_conditions(field, field_hash, module_name) : get_field_conditions(field, field_hash, module_name)
      conditions << field_conditions unless field_conditions.nil?
    end
    add_permission_conditions(conditions, module_name) unless @skip_search_permission || module_name.eql?('onboarding') || module_name.eql?('offboarding') || module_name.eql?('workspace') # temporarily added the workspace condition here until we have the corresponding privilege in place
    add_onb_ofb_permission_conditions(conditions, module_name) if module_name.eql?('onboarding') || module_name.eql?('offboarding')
    conditions.join(' AND ')
  end

  def add_permission_conditions(conditions, module_name)
    if Account.current.itsm_task_search?
      return if module_name.to_sym == :freshrelease_tasks
      conditions << workspace_permission(module_name)
    else
      conditions << workspace_permission(module_name) if module_name.to_sym != :task
    end
  end

  def add_onb_ofb_permission_conditions(conditions, module_name)
    requester_fql = Search::Fql.new('requester_id', User.current.id)
    if module_name.eql?('onboarding') && !any_workspace_privilege?(:view_all_onboarding_requests)
      conditions << requester_fql.parenthesize.to_s
    elsif module_name.eql?('offboarding') && !any_workspace_privilege?(:view_all_offboarding_requests)
      conditions << requester_fql.parenthesize.to_s
    end
  end

  def any_workspace_privilege?(privilege)
    User.current&.user_workspaces(privilege).present?
  end

  # wf_conditions example. {"all" => [{}, {}], "any" => [{}, {}]}
  def transform_advanced_fields(wf_conditions, module_name)
    @module_name = module_name
    global_conditions = []
    wf_conditions.each do |match_condition, conditions_set|
      next if conditions_set.blank?
      conditions = fetch_field_conditions(conditions_set, module_name)
      fql_set = conditions.join(" #{MATCH_CONDITION_MAPPING[match_condition]} ")
      global_conditions << "(#{fql_set})"
    end
    add_permission_conditions(global_conditions, module_name)
    global_conditions.join(' AND ')
  end

  def fetch_field_conditions(conditions_set, module_name)
    conditions = []
    matching_filter = conditions_set&.find { |filter| filter['condition'] == 'workspace_id' }
    ws_cond_value = matching_filter["value"] if matching_filter.present?
    conditions_set.each do |field|
      next if skip_field_condition?(module_name, ws_cond_value, field)
      handle_change_lookup(field)
      # skip trashed condition for release search fql query.
      next if %w(release).include?(module_name) && field['condition'].eql?('trashed')
      field_hash = get_field_hash(field, module_name)
      advanced_lookup_multi_conditions(field, field_hash) if lookup_or_multi_field?(field)
      field_conditions = get_advanced_field_conditions(field, field_hash, module_name)
      conditions << field_conditions unless field_conditions.nil? || field_conditions.strip == "()"
    end
    conditions
  end

  def skip_field_condition?(module_name, ws_cond_value, field)
    case module_name
    when 'ticket'
      workspace_id = fetch_ws_id(ws_cond_value)
      (Workspace.current_workspace(workspace_id).memoized_archived_ticket_fields.key?(field['ff_name']) || ['helpdesk_subscriptions.user_id', "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.trashed_column}"].include?(field['condition']))
    when 'change'
      CHANGE_FIELDS_SKIP.include?(field['condition'])
    else
      false
    end
  end

  def fetch_ws_id(ws_cond_value)
    return ws_cond_value if ws_cond_value.blank?
    ws_cond_value = ws_cond_value.to_s.split(',').map(&:to_i)
    return Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if show_global_filters?(ws_cond_value)
    ws_cond_value.first
  end

  # We need use global ws in two cases
  # 1. When the more than 1 clients/workspaces are selected
  # 2. When all workspace is selected from UI
  def show_global_filters?(ws_cond_value)
    ws_cond_value.size > 1 || (ws_cond_value.one? && ws_cond_value.first == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def get_field_hash(field, module_name)
    field = modify_associated_itam_category_field(field) if associated_itam_category_field?(field)
    field_hash = {}
    field_hash[:cond_field] = (COLUMN_MAPPING[field['condition'].to_sym].presence || field['condition'])
    field_hash[:associated_module] = !(field['evaluate_on'].eql?(module_name) || field['evaluate_on'].nil?)
    if date_field?(field_hash[:cond_field])
      field_hash[:date_time_field] = true
    elsif number_or_decimal_field?(field_hash[:cond_field])
      field_hash[:number_decimal_field] = true
    end
    field_hash[:field_values] = get_field_values(field, field_hash)
    field_hash[:operator] = field['operator']
    field_hash
  end

  def modify_associated_itam_category_field(field) # only nested field data is supported in search (i.e the parent data {"condition" => "associated_itam_category", "operator" => "is", "value" => <CI category>, "evaluate_on" => "associated_inventory"} is not supported in search )
    field['nested_fields'].first
  end

  def associated_itam_category_field?(field)
    field['condition'] == 'associated_itam_category'
  end

  def date_field?(cond_field)
    cond_field.include?('datetime_') || (cond_field.include?('ff_date') || cond_field.include?('gf_date'))
  end

  def number_or_decimal_field?(cond_field)
    (cond_field =~ /(ff_int|ff_decimal|gf_int|gf_decimal|long_ch|decimal_ch|gf_long)/) == 0
  end

  def lookup_or_multi_field?(field)
    field.dig('datasource').present? || ((field['condition']&.starts_with?('helpdesk_ticket_additional_data') || field['condition']&.starts_with?('itil_change_additional_data')) && field['condition']&.include?('lf_bigint_')) || field['condition']&.include?('mstf_') || field['condition']&.include?('mscf_')
  end

  def fields_not_in_search?(cond_field, module_name)
    return false if module_filters_v2?(module_name)
    return false if Account.current.itsm_task_search? && module_name.eql?('task')
    FIELDS_NOT_IN_SEARCH.include?(cond_field)
  end

  def module_filters_v2?(module_name)
    case module_name
    when 'ticket', 'change'
      true
    else
      false
    end
  end

  def apply_permission_filter(module_name)
    ((module_name.to_sym) != :task ) && (!User.current.agent.safe_send("all_#{module_name}s_permission") || (Account.current.secret_groups_enabled? && module_name.inquiry.ticket? && User.current.unaccessible_group_ids_to_user.size > 0))
  end

  # not fetching text and para fields as we don't support in list view filtering
  def get_ticket_field_info
    @ticket_field_info_details ||= begin
      field_info_map = {}
      all_fields = Workspace.current_workspace(@filter_workspace_id).all_ticket_custom_fields.select { |field| !field.field_type.in?(Import::CustomField::NON_FILTERABLE_FIELD_TYPES) && field.deleted == false }
      all_fields.each do |field_obj|
        col_name = field_obj.field_column_name
        if col_name.present?
          field_hash = {
            id: field_obj.id,
            column: col_name,
            type: field_obj.field_type.to_sym,
            level: field_obj.level || 1
          }
          field_hash.merge!(date_only_field: field_obj.date_only?) if field_obj.field_type.eql?('custom_date')
          field_info_map[col_name] = field_hash
        end
      end
      field_info_map
    end
  end

  def get_field_values(field, field_hash)
    return (NON_CUSTOMISABLE_DATE_FIELDS.include?(field_hash[:cond_field]) ? field['value'].to_s.split(",") : [field['value']]) if FIELDS_SKIP_ENCODING.include?(field_hash[:cond_field]) or field_hash[:date_time_field]
    return field['value'] if field['value'].is_a?(Array)
    field['value'].to_s.split(',').map { |value| encode_value(value) }
  end

  def get_field_conditions(field, field_hash, module_name)
    if CUSTOM_TABLE_NAMES.any? { |table_name| field_hash[:cond_field].include?(table_name) }
      transform_flexifield_filter(field['condition'].split(".").last, field_hash)
    elsif MODULE_SPECIFIC_FIELD.eql? field_hash[:cond_field]
      transform_group_id(field_hash[:cond_field], field_hash[:field_values], module_name)
    elsif field_hash[:cond_field].eql?('workspace_id') || (Account.current.itsm_task_search? && field_hash[:cond_field].eql?('parent_workspace_id'))
      transform_ws_id(field_hash[:cond_field], field_hash[:field_values], module_name)
    elsif field_hash[:cond_field].present?
      transform_field(field_hash[:cond_field], field_hash[:field_values], field_hash[:operator])
    end
  end

  def get_basic_field_conditions(field, field_hash, module_name)
    field_conditions = []
    field_conditions << get_field_conditions(field, field_hash, module_name)
    field_conditions << transform_multi_unassigned(field, field_hash[:operator]) if field_hash[:lookup_multi_unassigned]
    join_by = field_hash[:operator].eql?('is_not_in') ? ' AND ' : ' OR '
    "(#{field_conditions.reject(&:empty?).join(join_by)})"
  end

  def get_advanced_field_conditions(field, field_hash, module_name)
    field_conditions = []
    field_conditions << if CUSTOM_TABLE_NAMES.any? { |table_name| field_hash[:cond_field].include?(table_name) }
      transform_advanced_flexifield_filter(field['condition'].split(".").last, field_hash)
    elsif field_hash[:associated_module]
      transform_associated_module_field(field_hash[:cond_field], field_hash[:field_values], field_hash[:operator])
    elsif MODULE_SPECIFIC_FIELD.eql? field_hash[:cond_field]
      transform_advanced_group_id(field_hash[:cond_field], field_hash[:field_values], field_hash[:operator], module_name)
    elsif field_hash[:cond_field].eql?('workspace_id')
      transform_ws_id(field_hash[:cond_field], field_hash[:field_values], module_name)
    elsif field_hash[:cond_field].present?
      transform_field(field_hash[:cond_field], field_hash[:field_values], field_hash[:operator])
    end
    field_conditions << transform_multi_unassigned(field, field_hash[:operator]) if field_hash[:lookup_multi_unassigned]
    field_conditions += transform_nested_fields(field) if field['nested_fields'].present? && !associated_itam_category_field?(field)
    join_by = (field_hash[:operator] == 'is_not_in' || field['nested_fields'].present?) ? ' AND ' : ' OR '
    "(#{field_conditions.reject(&:empty?).join(join_by)})"
  end

  def permissible_filter(module_name)
    module_name = module_name.inquiry
    owner_query = if module_name.ticket?
                      transform_responder_id('responder_id', [User.current.id])
                  else
                       transform_owner_id('owner_id', [User.current.id]) 
                  end
    if User.current.agent.safe_send("group_#{module_name}s_permission")
      if module_name.ticket?
        owner_query = transform_group_id('group_id', ['-1'], module_name) + ' AND ' + owner_query
      end
      add_or_condition([transform_group_id('group_id', ['0'], module_name), owner_query])
    elsif module_name.ticket? && User.current.agent.safe_send("assigned_tickets_permission")
      agent_group_ids = User.current.agent_groups.pluck(:group_id).insert(0, '-1')
      return owner_query + ' AND ' + transform_group_id('group_id', agent_group_ids, module_name)
    elsif module_name.inquiry.ticket? && Account.current.secret_groups_enabled? && User.current.agent.safe_send("all_#{module_name}s_permission")
      add_or_condition([transform_group_id('group_id', (Account.current.groups_from_cache.map(&:id) - User.current.unaccessible_group_ids_to_user).insert(0, 0), module_name)])
    else
      owner_query
    end
  end

  def workspace_permission(module_name, sub_module_type = nil)
    if module_name.inquiry.ticket?
      agent_fql = Search::Fql.new('responder_id', User.current.id)
      workspace_permissions_fql = Workspace::PermissibleQuery::TicketsGlobalSearch.build(User.current, fetch_privilege)
    elsif module_name.eql?('journey')
      agent_fql, workspace_permissions_fql = handle_journey_workspace_permission(sub_module_type)
    elsif Account.current.itsm_task_search? && module_name.eql?('task')
      agent_fql = Search::Fql.new('owner_id', User.current.id)
      workspace_permissions_fql = Workspace::PermissibleQuery::TasksSearch.build(User.current)
    else
      agent_fql = Search::Fql.new('owner_id', User.current.id)
      workspace_permissions_fql = Workspace::PermissibleQuery::PcrGlobalSearch.build(User.current, module_name.to_sym,
        CommonConstants::VIEW_PRIVILEGE_MAPPING[module_name.to_sym])
    end
    workspace_permissions_fql.to_s.blank? ? agent_fql.parenthesize.to_s : workspace_permissions_fql.parenthesize.to_s
  end

  def handle_journey_workspace_permission(sub_module_type)
    use_jr_prefix = @sub_module_type.eql?(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE) || sub_module_type.eql?(Dashboard::Constants::JOURNEY_ACTIVITY_TYPE)
    agent_fql = Search::Fql.new(use_jr_prefix ? 'journeyrequest.owner_id' : 'owner_id', User.current.id)
    workspace_permissions_fql = Workspace::PermissibleQuery::JourneyRequestsGlobalSearch.build(User.current)
    workspace_permissions_fql = Search::Fql.create_from_query( workspace_permissions_fql.to_s.gsub('owner_id', 'journeyrequest.owner_id').gsub('workspace_id', 'journeyrequest.workspace_id').gsub('group_id', 'journeyrequest.group_id') ) if use_jr_prefix
    [agent_fql, workspace_permissions_fql]
  end

  def fetch_privilege
    (defined?(@action) && @action == 'export') ? :export_tickets : :manage_tickets
  end
  # create group_by hash which will be sent to search service group by hash. It is used for aggs by field_name
  # sample level_1 => {"field_name" => "status", "missing" => true/false}
  def group_by_field(field, missing = false, limit = 100, order = nil, context = '' )
    group_by = {}
    group_by['field'] = group_by_field_name(field, context)
    group_by['missing'] = missing
    group_by['limit'] = limit
    group_by['order'] = order if order.present?
    group_by
  end

  def group_by_field_name(f_name, context = '')
    fname = COLUMN_MAPPING[f_name].presence || f_name
    fname = "#{NOT_ANALYZED_COLUMNS[fname.to_sym]}.not_analyzed" if NOT_ANALYZED_COLUMNS.key?(fname.to_sym) && !context.eql?('journeyDashboard')
    fname = "#{fname}.not_analyzed" if fname.include?("ffs_") or fname.include?("string_")
    fname = 'custom_multi_select_dropdown_with_tags'  if fname.include?('lf_bigint_')
    fname
  end

  # For handling responder ids
  [%w(transform_owner_id owner_id), %w(transform_responder_id responder_id), %w(transform_watcher_ids watcher_ids), %w(transform_parent_owner_id parent_owner_id)].deep_freeze.each do |method_name, field|
    define_method method_name do |_field_name, values, field_operator = nil|
      if values.include?('0')
        values.delete('0')
        values.push(User.current.id)
      end
      transform_filter(field, values, field_operator)
    end
  end

  def transform_share_type_filter(field_name, values, field_operator = nil)
    if values.include?('1')
      values.delete('1')
      values.push(User.current.id)
      transform_filter('watcher_ids', values, field_operator)
    elsif values.include?('2')
      values.delete('2')
      values.push(User.current.id)
      @skip_search_permission = true
      transform_filter('sharer_ids', values, field_operator)
    end
  end

  def transform_status_page_ref_id(field_name, values, field_operator = nil)
    if field_operator.eql?('is_provided')
      '-status_page_ref_id:null'
    elsif field_operator.eql?('is_not_provided')
      'status_page_ref_id:null'
    end
  end

  def transform_post_incident_report_display_id(field_name, values, field_operator = nil)
    if field_operator.eql?('is_provided')
      '-post_incident_report_display_id:null'
    elsif field_operator.eql?('is_not_provided')
      'post_incident_report_display_id:null'
    end
  end

  def transform_responder_filter(field_name, values, field_operator = nil)
    group_ids = User.current.agent_group_ids.presence || [0]
    @skip_search_permission = true
    transform_filter('responder_group_ids', group_ids, field_operator)
  end

  def transform_ml_predicted_filter(field_name, values, field_operator = nil)
    'show_ml_tfs:true'
  end

  # For handling group id
  def transform_group_id(field_name, values, module_name = nil)
    values = handle_group_id_values(values, module_name)
    "(#{Search::Utils.build_freshquery( { 'group_id': values })})"
  end

  def transform_advanced_group_id(field_name, values, field_operator, module_name = nil)
    values = handle_group_id_values(values, module_name)
    to_fql_csv_notation(key: 'group_id', values: values, operator: field_operator)
  end

  def handle_group_id_values(values, module_name)
    if values.include?('0')
      values.delete('0')
      values.concat(User.current.privileged_groups(CommonConstants::VIEW_PRIVILEGE_MAPPING[module_name.to_sym]))
    end
    if values.include?('-1')
      values.delete('-1')
      values.push(0)
    end
    values
  end

  def transform_ws_id(field_name, values, module_name)
    if values.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
      values.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
      privilege = module_name.inquiry.ticket? ? :manage_tickets : "view_#{module_name}s".to_sym
      values.concat(User.current.user_workspaces_exclude_global(privilege).collect(&:display_id))
    end
    "(#{Search::Utils.build_freshquery( { 'workspace_id': values })})" if values.present?
  end

  # For handling status
  def transform_status(field_name, values, field_operator = nil)
    if values.include?('0') && @module_name != Dashboard::Constants::MODULE_TYPE_VS_NAME[9].to_s
      values.delete('0')
      values.concat(Helpdesk::TicketStatus.unresolved_statuses(Account.current))
    end
    transform_filter(field_name, values, field_operator)
  end

  def transform_known_error(field_name, values, field_operator = nil)
      if values.include?("0")
        values.delete("0")
        values.push(false)
      elsif values.include?("1")
        values.delete("1")
        values.push(true)
      end
      transform_filter(field_name, values, field_operator)
  end

  # Handle conditions with null queries
  def transform_filter(field_name, values, field_operator = nil)
    # Used for planned_start_date and planned_end_date filters. created_at, due_by, frdue_by has their specific handling present in their transform methods.
    return transform_date_field(field_name, values, field_operator) if FIELDS_SKIP_ENCODING.include?field_name
    if NULL_VALUE_FIELDS.include?field_name and values.include?('-1')
      values.delete('-1')
      values.push('0')
    end
    STRING_FIELDS.include?(field_name) ? to_fql_csv_notation(key: field_name, values: values, enclose_string: true, operator: field_operator) : to_fql_csv_notation(key: field_name, values: values, operator: field_operator)
  end

  # handling flexifields
  def transform_flexifield_filter(field_name, field_hash)
    values = field_hash[:field_values]
    return if values.blank?
    is_datetime_field, field_operator = field_hash[:date_time_field], field_hash[:operator]
    return transform_date_field(field_name, values, field_operator) if is_datetime_field
    return transform_boolean_field(field_name, values.first) if field_name.starts_with?('ff_boolean') || field_name.starts_with?('gf_boolean')
    to_fql_csv_notation(key: field_name, values: values, enclose_string: true)
  end

  def transform_advanced_flexifield_filter(field_name, field_hash)
    values = field_hash[:field_values]
    return if values.blank?
    field_operator = field_hash[:operator]
    field_name = field_name.sub('gf_int_', 'gf_int').sub('gf_decimal_', 'gf_decimal') if (field_name.starts_with?('gf_int_') || field_name.starts_with?('gf_decimal_')) && @module_name == 'ticket'
    if field_hash[:date_time_field]
      transform_date_field(field_name, values, field_operator)
    elsif field_name.starts_with?('ff_boolean') || field_name.starts_with?('gf_boolean') || field_name.starts_with?('boolean_ch')
      transform_boolean_field(field_name, values.first)
    elsif NUMBER_DECIMAL_STARTS_WITH.any? { |prefix| field_name.start_with?(prefix) }
      transform_number_decimal_field(field_name, values, field_operator)
    else
      to_fql_csv_notation(key: field_name, values: values, enclose_string: true, operator: field_operator)
    end
  end

  def transform_boolean_field(field_name, value)
    value.eql?('false') ? "(#{field_name}:#{value} OR #{field_name}:null)" : "#{field_name}:#{value}"
  end

  def separator
    Search::Utils::FIELD_ID_VALUE_SEPARATOR
  end

  def get_search_mapping_colname(field_name)
    field_details = get_ticket_field_info[field_name]
    field_type = field_details[:type]
    Search::Utils::SEARCH_READ_MAPPING[field_type.to_sym] || field_name
  end

  def transform_new_arch_values(col_name, values, field_name)
    mapping_hash = { col_name: col_name, values: [] }
    values.each { |value| get_search_mapping_values(col_name, value, get_ticket_field_info[field_name], mapping_hash) }
    to_fql_csv_notation(key: mapping_hash[:col_name], values: mapping_hash[:values], enclose_string: true)
  end

  def get_search_mapping_values(field_alias, field_value, field_hash, mapping_hash)
    case field_hash[:type].to_sym
      when :custom_text, :custom_dropdown, :nested_field, :nested_child
        if field_value.present?
          field_value = field_value.eql?('-1') ? "#{field_hash[:id]}#{separator}#{field_hash[:level]}#{separator}#{Search::Utils::UNASSIGNED_VALUE}" : "#{field_hash[:id]}#{separator}#{field_hash[:level]}#{separator}#{CGI.unescapeHTML(field_value)}"
        end
      when :custom_checkbox
        field_alias = "-#{field_alias}" unless field_value.to_bool
        field_value = field_hash[:column]
      else
        field_alias = field_hash[:column] if field_hash[:column].present?
    end
    mapping_hash[:col_name] = field_alias
    mapping_hash[:values] << field_value
  end

  def transform_number_decimal_field(field_name, values, field_operator)
    case field_operator.to_sym
    when :is
      "#{field_name}:#{values.first}"
    when :is_not
      "-#{field_name}:#{values.first}"
    when :is_greater_than_or_equal
      "#{field_name}:>#{values.first}"
    when :is_less_than_or_equal
      "#{field_name}:<#{values.first}"
    end
  end

  # For problem, change, release - Advance filter export with batches.
  def transform_display_id(field_name, values, field_operator)
    "#{field_name}:>#{values.first}"
  end

  def transform_associated_module_field(field_name, values, field_operator)
    return transform_boolean_field(field_name, values.first) if field_name.eql?('requester_vip')
    to_fql_csv_notation(key: field_name, values: values, operator: field_operator)
  end

  def transform_multi_unassigned(field, field_operator)
    field_info = send("get_#{@module_name}_field_info")
    field_id = field_info[field['condition'].split('.').last][:id]
    field_operator.eql?('is_not_in') ? "#{ms_field_ids_key}: #{field_id}" : "-#{ms_field_ids_key}: #{field_id}"
  end

  def ms_field_ids_key
    (@module_name == 'ticket') ? 'custom_multi_select_dropdown_fieldids' : 'custom_multi_select_dropdowns_field_ids'
  end

  def transform_nested_fields(field)
    field['nested_fields'].each_with_object([]) do |nested_query, arr|
      arr << to_fql_csv_notation(key: nested_query['condition'].split('.').last, values: get_field_values(nested_query, {}), enclose_string: true, operator: nested_query['operator'])
    end
  end

  # Only one value can be chosen
  def transform_date_field(field_name, value, field_operator = nil)
    value = value.first #=> One value in array as we do .split
    date_value = processed_date_value(value, field_operator)
    return safe_send(date_value, field_name) if respond_to?(date_value)
    if value.integer?
      (field_operator && field_operator.to_sym.eql?(:in_the_next)) ? "#{field_name}:>'#{Time.zone.now.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.since(value.to_i.minutes).utc.iso8601}'" : "#{field_name}:>'#{Time.zone.now.ago(value.to_i.minutes).utc.iso8601}' AND #{field_name}:< '#{Time.zone.now.utc.iso8601}'"
    elsif %w(is_after is_before).include?(field_operator) && Time.zone.parse(value).respond_to?(:strftime)
      time_value = Time.zone.parse(value).utc.iso8601
      (field_operator == 'is_after') ? "#{field_name}:>'#{time_value}'" : "#{field_name}:<'#{time_value}'"
    else
      start_date, end_date = value.split('-')
      if date_only_field?(field_name)
        "#{field_name}:>'#{Time.parse(start_date).to_fs(:db).in_time_zone('UTC').beginning_of_day.iso8601}' AND #{field_name}:<'#{Time.parse(end_date).to_fs(:db).in_time_zone('UTC').end_of_day.utc.iso8601}'"
      else
        "#{field_name}:>'#{Time.zone.parse(start_date).utc.iso8601}' AND #{field_name}:<'#{Time.zone.parse(end_date).end_of_day.utc.iso8601}'"
      end
    end
  end

  def date_only_field?(field_name)
    return get_task_date_only_fields[field_name] if Account.current.itsm_task_search? && @module_name.eql?('task') && @parent_module_name.present?
    get_ticket_field_info.dig(field_name, :date_only_field)
  end

  def processed_date_value(value, operator)
    (operator && Wf::Containers::Time::DATE_RANGE_OPERATORS.include?(operator.to_sym)) ? "#{operator}_#{value}" : value
  end

  def format_date_only_field_value(date, type = 'start')
    parsed_date = ::Time.parse(date.strftime("%Y-%m-%d")).to_fs(:db).in_time_zone('UTC')
    type.eql?('start') ? parsed_date.beginning_of_day.iso8601 : parsed_date.end_of_day.iso8601
  end

  def today(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
    end
  end

  def yesterday(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now.yesterday)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now.yesterday, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.yesterday.beginning_of_day.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.yesterday.end_of_day.utc.iso8601}'"
    end
  end

  def tomorrow(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now.tomorrow)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now.tomorrow, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.tomorrow.beginning_of_day.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.tomorrow.end_of_day.utc.iso8601}'"
    end
  end

  def week(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now.beginning_of_week)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now.end_of_week, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.beginning_of_week.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_week.utc.iso8601}'"
    end
  end

  def month(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now.beginning_of_month)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now.end_of_month, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.beginning_of_month.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_month.utc.iso8601}'"
    end
  end

  def year(field_name)
    if date_only_field?(field_name)
      "#{field_name}:>'#{format_date_only_field_value(Time.zone.now.beginning_of_year)}' AND #{field_name}:<'#{format_date_only_field_value(Time.zone.now.end_of_year, 'end')}'"
    else
      "#{field_name}:>'#{Time.zone.now.beginning_of_year.utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_year.utc.iso8601}'"
    end
  end

  def two_months(field_name)
    "#{field_name}:>'#{Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
  end

  def six_months(field_name)
    "#{field_name}:>'#{Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
  end

  # def one_year, def one_and_half_year, def two_years, def three_years are defined for archived tickets
  MONTHS_NUMERIC_MAPPING.each do |method_name, month|
    define_method method_name do |field_name|
      "#{field_name}:>'#{Time.zone.now.beginning_of_day.ago(month.months).utc.iso8601}' AND #{field_name}:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
    end
  end

  # in_the_last_one_day, in_the_last_one_week, in_the_last_one_month, in_the_last_two_months, in_the_last_six_months
  # in_the_next_one_day, in_the_next_one_week, in_the_next_one_month, in_the_next_two_months, in_the_next_six_months
  %w(one_day one_week one_month two_months six_months one_year).each do |date_range|
    Wf::Containers::Time::DATE_RANGE_OPERATORS.each do |operator|
      if operator == :in_the_last
        define_method "#{operator}_#{date_range}" do |field_name|
          if date_only_field?(field_name)
            "#{field_name}:>'#{format_date_only_field_value(::Time.zone.now.ago(Wf::Containers::Time::DATE_RANGE_MAPPING[date_range]))}' AND #{field_name}:<'#{format_date_only_field_value(::Time.zone.now.ago(1.day), 'end')}'"
          else
            "#{field_name}:>'#{::Time.zone.now.ago(Wf::Containers::Time::DATE_RANGE_MAPPING[date_range]).utc.iso8601}' AND #{field_name}:<'#{::Time.zone.now.utc.iso8601}'"
          end
        end
      else
        define_method "#{operator}_#{date_range}" do |field_name|
          if date_only_field?(field_name)
            "#{field_name}:>'#{format_date_only_field_value(::Time.zone.now.since(1.day))}' AND #{field_name}:<'#{format_date_only_field_value(::Time.zone.now.since(Wf::Containers::Time::DATE_RANGE_MAPPING[date_range]), 'end')}'"
          else
            "#{field_name}:>'#{::Time.zone.now.utc.iso8601}' AND #{field_name}:<'#{::Time.zone.now.since(Wf::Containers::Time::DATE_RANGE_MAPPING[date_range]).utc.iso8601}'"
          end
        end
      end
    end
  end

  def transform_created_at(field_name, value, field_operator = nil)
    return transform_date_field(field_name, value, field_operator) if %w(in_the_last in_the_next).include?(field_operator)
    value = value.first #=> One value in array as we do .split
    case value
    when 'today'
      "created_at:>'#{Time.zone.now.beginning_of_day.utc.iso8601}'"
    when 'yesterday'
      "created_at:>'#{Time.zone.now.yesterday.beginning_of_day.utc.iso8601}' AND created_at:<'#{Time.zone.now.beginning_of_day.utc.iso8601}'"
    when 'week'
      "created_at:>'#{Time.zone.now.beginning_of_week.utc.iso8601}'"
    when 'last_week'
      "created_at:>'#{Time.zone.now.beginning_of_day.ago(7.days).utc.iso8601}'"
    when 'month'
      "created_at:>'#{Time.zone.now.beginning_of_month.utc.iso8601}'"
    when 'last_month'
      "created_at:>'#{Time.zone.now.beginning_of_day.ago(1.month).utc.iso8601}'"
    when 'two_months'
      "created_at:>'#{Time.zone.now.beginning_of_day.ago(2.months).utc.iso8601}'"
    when 'six_months'
      "created_at:>'#{Time.zone.now.beginning_of_day.ago(6.months).utc.iso8601}'"
    else
      if value.respond_to?(:strftime)
        "created_at:>'#{value.utc.iso8601}'"
      elsif value.integer?
        "created_at:>'#{Time.zone.now.ago(value.to_i.minutes).utc.iso8601}'"
      else
        return "created_at:>'#{Time.zone.parse(value).utc.iso8601}'" unless value.split('-').size.eql?(2)
        start_date, end_date = value.split('-')
        "created_at:>'#{Time.zone.parse(start_date).utc.iso8601}' AND created_at:<'#{Time.zone.parse(end_date).end_of_day.utc.iso8601}'"
      end
    end
  end

  def transform_updated_at(field_name, value, field_operator = nil)
    return transform_date_field(field_name, value, field_operator) if %w(in_the_last in_the_next on is_in_the_range).include?(field_operator)
    value = value.first
    "updated_at:>'#{Time.zone.parse(value).utc.iso8601}'"
  end

  # due date for task in dashboard
  def transform_due_date(field_name, values, field_operator = nil)
    return transform_date_field(field_name, values, field_operator) if @module_name == Dashboard::Constants::MODULE_TYPE_VS_NAME[9].to_s
    queries = []
    values.each do |value|
      task_due_date = Dashboard::Constants::TASK_DUE_BY_TYPES_KEYS_BY_TOKEN
      case value.to_i
        when task_due_date[:overdue] #Overdue
          queries << "due_date:<'#{Time.zone.now.utc.iso8601}'"
        when task_due_date[:duetoday] #Due Today
          queries << "due_date:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND due_date:<'#{Time.zone.now.end_of_day.utc.iso8601}'"
        when task_due_date[:upcoming] #Upcoming
          queries << "due_date:>'#{Time.zone.now.utc.iso8601}' "
        end
    end
    ola_enabled_statuses_query = Itil::ItTask.permissible_taskable_types.each_with_object([]) do |mod, result|
      result << "#{to_fql_csv_notation(key: 'status', values: Task::Status.fetch_active_and_ola_enabled_status_ids(mod.demodulize.downcase))} AND taskable_type:'#{mod}'"
    end
    "#{add_or_condition(queries)} AND (#{add_or_condition(ola_enabled_statuses_query)})"
  end

  def transform_due_by(field_name, values, field_operator = nil)
    return "(#{transform_date_field(field_name, values, field_operator)}) AND (#{to_fql_csv_notation(key: 'status', values: sla_on_statuses)})" if %w(in_the_last in_the_next on is_in_the_range).include?(field_operator)
    queries = []
    include_operator = [nil, 'is_in', 'due_by_op'].include?(field_operator)
    values.each do |value|
      queries << get_due_by_query(value, include_operator)
    end
    "#{add_or_condition(queries)} AND (#{to_fql_csv_notation(key: 'status', values: sla_on_statuses)})"
  end

  def sla_on_statuses
    case @module_name
    when 'change'
      Account.current.change_status_id_by_sla_timer_from_cache[:on]
    else
      Account.current.donot_stop_sla_statuses_from_cache
    end
  end

  def get_due_by_query(value, include_operator)
    case value.to_i
    # Overdue
    when TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due]
      include_operator ? "due_by:<'#{Time.zone.now.utc.iso8601}'" : "due_by:>'#{Time.zone.now.utc.iso8601}'"
    # Today
    when TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today]
      include_operator ? "due_by:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND due_by:<'#{Time.zone.now.end_of_day.utc.iso8601}'" : "due_by:<'#{Time.zone.now.beginning_of_day.utc.iso8601}' OR due_by:>'#{Time.zone.now.end_of_day.utc.iso8601}'"
    # Tomorrow
    when TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_tomo]
      include_operator ? "due_by:>'#{Time.zone.now.tomorrow.beginning_of_day.utc.iso8601}' AND due_by:<'#{Time.zone.now.tomorrow.end_of_day.utc.iso8601}'" : "due_by:<'#{Time.zone.now.tomorrow.beginning_of_day.utc.iso8601}' OR due_by:>'#{Time.zone.now.tomorrow.end_of_day.utc.iso8601}'"
    # Next 8 hours
    when TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_next_eight]
      include_operator ? "due_by:>'#{Time.zone.now.utc.iso8601}' AND due_by:<'#{8.hours.from_now.utc.iso8601}'" : "due_by:<'#{Time.zone.now.utc.iso8601}' OR due_by:>'#{8.hours.from_now.utc.iso8601}'"
    end
  end

   def transform_frdueby(field_name, values, field_operator = nil)
    return "(#{transform_date_field(field_name, values, field_operator)}) AND (#{to_fql_csv_notation(key: 'status', values: Account.current.donot_stop_sla_statuses_from_cache)}) AND ticket_states_agent_responded_at:null" if %w(in_the_last in_the_next on is_in_the_range).include?(field_operator)
    queries = []
    include_operator = [nil, 'is_in', 'due_by_op'].include?(field_operator)
    values.each do |value|
      case value.to_i
      # Overdue
      when TicketConstants::FR_DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due]
        queries << (include_operator ? "frDueBy:<'#{Time.zone.now.utc.iso8601}'" : "frDueBy:>'#{Time.zone.now.utc.iso8601}'")
      # Today
      when TicketConstants::FR_DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today]
        queries << (include_operator ? "frDueBy:>'#{Time.zone.now.beginning_of_day.utc.iso8601}' AND frDueBy:<'#{Time.zone.now.end_of_day.utc.iso8601}'" : "frDueBy:<'#{Time.zone.now.beginning_of_day.utc.iso8601}' OR frDueBy:>'#{Time.zone.now.end_of_day.utc.iso8601}'")
      end
    end
    "#{add_or_condition(queries)} AND (#{to_fql_csv_notation(key: 'status', values: Account.current.donot_stop_sla_statuses_from_cache)}) AND ticket_states_agent_responded_at:null"
  end

  def transform_state(field_name, values, field_operator = nil)
    is_journey_module = @module_name == Dashboard::Constants::MODULE_TYPE_VS_NAME[9].to_s
    return transform_filter(field_name, values, field_operator) unless is_journey_module && field_operator == 'due_by_op'

    state_values = values.map(&:to_s)
    state_queries = []

    Time.use_zone(User.current.time_zone) do
      config = ListView::Configs::Journeys::JourneyRequestActivityConfig.new('journeys.journey_request_activity')
      # For journey activity custom filters, map state to the same due-date windows used by default filters.
      state_queries << config.near_due_date_activities_filter if state_values.include?('1')
      state_queries << config.overdue_activities_filter if state_values.include?('2')
    end

    return add_or_condition(state_queries) if state_queries.present?
    transform_filter(field_name, values, field_operator)
  end

  def transform_type(field_name, values, field_operator = nil)
    if @module_name == Dashboard::Constants::MODULE_TYPE_VS_NAME[9].to_s
      to_fql_csv_notation(key: field_name, values: values, operator: field_operator)
    else
      to_fql_csv_notation(key: field_name, values: values.map { |val| TicketConstants::ESM_TICKET_TYPES_BY_NAME[val] }, operator: field_operator)
    end
  end
  alias_method :transform_ticket_type_id, :transform_type

  def add_or_condition(queries)
    # queries = ["due_by:<2019-10-14T06:44:12Z", "due_by:>'2019-10-13T18:30:00Z' AND due_by:<'2019-10-14T18:29:59Z'"] will be transformed to
    # "((due_by:<2019-10-14T06:44:12Z) OR (due_by:>'2019-10-13T18:30:00Z' AND due_by:<'2019-10-14T18:29:59Z'))" 
    "(#{(queries.size > 1) ? "(#{queries.join(") OR (")})" : queries[0]})"
  end

  def transform_xla_score_level(_field_name, values, field_operator = nil)
    int_values = values.filter_map { |v| ::XlaConstants::SCORE_LEVEL_ENUM[v.to_sym]&.to_s }
    to_fql_csv_notation(key: 'xla_score_level', values: int_values, operator: field_operator)
  end

  def transform_xla_score(field_name, values, field_operator = nil)
    transform_number_decimal_field(field_name, values, field_operator)
  end

  # for common transform fields
  def transform_field(field_name, values, field_operator = nil)
    field_name = FRESHQUERY_TRANSFORM_FIELDS[field_name] if FRESHQUERY_TRANSFORM_FIELDS.key?(field_name) && @module_name != Dashboard::Constants::MODULE_TYPE_VS_NAME[9].to_s
    safe_send("transform_#{field_name}".downcase, field_name, values, field_operator) rescue transform_filter(field_name, values, field_operator)
  end

  def encode_value(value)
    # Hack to handle special chars in query
    value.gsub(/\\/, '\\\\\\\\').gsub(/[']/, '\'' => "\\'").gsub('$$$', ',')
  end

  def decode_values(values)
    # Hack to handle special characters ' " \ in query
    values.gsub(SINGLE_QUOTE, '\'').gsub(DOUBLE_QUOTE, '\"').gsub(BACK_SLASH, '\\\\\\\\')
  end

  def lookup_condition(field, field_hash)
    field_hash[:cond_field] = 'custom_multi_select_dropdown_with_tags'
    field['ff_name'] = Ticket::ApiTicketHelper.display_name(field['ff_name'])
    values = field['value'].split(',').map do |value|
      value.eql?('-1') ? "'#{field['ff_name']}_#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}'" : "'#{field['ff_name']}_#{value}'"
    end
    field_hash[:field_values] = [values]
  end

  def advanced_lookup_multi_conditions(field, field_hash)
    field_hash[:cond_field] = 'custom_multi_select_dropdown_with_tags'
    field['ff_name'] = field['ff_name'].present? ? Ticket::ApiTicketHelper.display_name(field['ff_name']) : field['condition']
    values = field['value'].split(',').map do |value|
      if value.eql?('-1')
        field_hash[:lookup_multi_unassigned] = true
        nil
      else
        "'#{field['ff_name']}_#{value}'"
      end
    end
    field_hash[:field_values] = values.compact
  end

  private

  def set_instance_variables(module_name, ticket_search_doc)
    @ticket_search_doc = ticket_search_doc
    @skip_search_permission = false
    if Account.current.safe_send('itsm_task_search?') && module_name.end_with?('_tasks')
      set_module_names(module_name)
    else
      @module_name = module_name
    end
  end

  def set_module_names(module_name)
    @module_name = (module_name == 'freshrelease_tasks') ? module_name : 'task'
    @parent_module_name = (module_name == 'all_tasks' || module_name == 'freshrelease_tasks') ? nil : module_name.sub(/_tasks$/, '')
  end

  def handle_change_lookup(field)
    field['value'] = field['value'].map { |v| v['id'] }.join(',') if ((field['condition']&.starts_with?('itil_change_additional_data') && field['condition']&.include?('lf_bigint_')) || field['condition']&.include?('mscf_')) && field['value'].is_a?(Array)
  end

  def get_change_field_info
    @change_field_info_details ||= begin
      Account.current.change_fields_from_cache.each_with_object({}) do |field_obj, field_info_map|
        next if field_obj.deleted || field_obj.field_type.in?(Import::CustomField::NON_FILTERABLE_FIELD_TYPES)
        col_name = field_obj.column_name
        field_info_map[col_name] = {
          id: field_obj.id,
          column: col_name,
          type: field_obj.field_type.to_sym,
          level: field_obj.level || 1
        } if col_name.present?
      end
    end
  end

  def get_task_date_only_fields
    date_only_map = {}
    task_fields = Account.current.task_fields_from_cache(@parent_module_name)
    task_fields.each do |field_obj|
      next if field_obj.deleted || field_obj.field_type != :custom_date
      col_name = field_obj.column_name
      date_only_map[col_name] = field_obj.date_only? if col_name.present?
    end
    date_only_map
  end
end
