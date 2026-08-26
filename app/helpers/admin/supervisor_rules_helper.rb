module Admin::SupervisorRulesHelper
	include Admin::Constants::SupervisorRuleConstants
  include LookupDataHelperMethods

	def event_placeholders
		{:events => []}
	end

	def supervisor_rule_fetch(va_rules)
		supervisor_rules = va_rules.group_by(&:workspace_id)
		supervisor_rules.each do |_workspace, items|
    	items.sort_by! { |df| [df.active ? 0 : 1] }
    end
	end

  def filters_with_grouping
    filter_grouping = []
    fetch_config('filter_field_groups').each { |grp_name| filter_grouping.concat(safe_send("#{grp_name}_fields")) }
    filter_grouping.concat(other_fields)
  end

  def ticket_fields
    [{
      name: I18n.t('admin.workflow.ticket_fields'),
      value: I18n.t('admin.workflow.ticket_fields'),
      type: 'multilevel',
      fields: ticket_fields_list
    }]
  end

  def ticket_fields_list
    ticket_fields = fields_hash(TICKET_FIELDS)
    ticket_fields.concat(fields_hash(fetch_config('workspace_condition_field')))
    add_custom_filters(ticket_fields)
    add_multi_select_filters(ticket_fields)
    add_lookup_filters(ticket_fields)
    ticket_fields.reject! { |item| item[:name] == -1 && item[:value] == LINE_SEPARATOR }
    ticket_fields.each do |hash|
      hash[:evaluate_on] ||= 'ticket'
      hash[:visible] = true
    end
    ticket_fields
  end

  def requester_name_fields
    fields_hash(REQUESTER_NAME_FIELD)
  end

  def contact_fields
    [{
      name: I18n.t('admin.supervisor_rule.contact_fields.label'),
      value: I18n.t('admin.supervisor_rule.contact_fields.label'),
      type: 'multilevel',
      fields: contact_fields_list
    }]
  end

  def contact_fields_list
    contact_fields = fields_hash(CONTACT_FIELDS)
    add_customer_custom_fields contact_fields, 'contact'
    contact_fields.each_with_object([]) do |f, field_hash_array|
      next if UNSUPPORTED_FIELD_TYPES.include?(f[:field_type].to_s) ||
        (f[:name] == -1 && f[:value] == LINE_SEPARATOR)
      f[:evaluate_on] = 'requester'
      f[:visible] = true
      field_hash_array << f
    end
  end

  def client_fields
    [{
      name: I18n.t('admin.supervisor_rule.client_fields.label'),
      value: I18n.t('admin.supervisor_rule.client_fields.label'),
      type: 'multilevel',
      fields: client_fields_list
    }]
  end

  def client_fields_list
    custom_fields = current_account.workspace_form_from_cache&.custom_fields
    return [] if custom_fields.blank?

    special_case = [['', t('none')]]

    custom_fields.filter_map do |field|
      next if UNSUPPORTED_FIELD_TYPES.include?(field.field_type.to_s)
      cf_hash = {
        id: field.id,
        name: field.name.to_s,
        value: field.label,
        field_type: field.field_type,
        domtype: field.dom_type,
        action: 'set_custom_field',
        operatortype: Va::Constants::CF_CUSTOMER_TYPES.fetch(field.field_type.to_s, 'text')
      }
      cf_hash[:choices] = special_case + field.custom_field_choices.map { |c| [c.id, c.value] } if field.field_type == :custom_dropdown
      cf_hash[:evaluate_on] = 'workspace'
      cf_hash[:visible] = true
      cf_hash
    end
  end

  def other_fields
    other_fields = fields_hash(EMAIL_BASED_FIELDS) + fields_hash(TIME_BASED_FIELDS)
    other_fields += time_based_filter_on_custom_status
    other_fields + fields_hash(INTERACTION_BASED_FIELDS)
  end

  def time_based_filter_on_custom_status
    field_list = []
    add_custom_time_status_filters(field_list)
    field_list.each { |field| field[:evaluate_on] = 'ticket' }
    field_list
  end

  def fields_hash(fields)
    ignorable_fields = fetch_config('ignorable_condition_fields')
    fields.filter_map do |field|
      hash = build_field_hash(field)
      next if ignorable_fields.include?(hash[:name])
      next if hash[:name] == 'category' && !Account.current.features_included?(:default_category)
      process_field(hash)
    end
  end

  def build_field_hash(field)
    {
      name: field[0],
      value: (field[1] == LINE_SEPARATOR) ? field[1] : CustomTranslate.by_strategy(field[1]),
      operatortype: field[2],
      domtype: field[3],
      evaluate_on: (field[4].to_s.empty? && field[1] != LINE_SEPARATOR) ? 'ticket' : field[4]
    }
  end

  def process_field(field)
    process_department_field(field) if field[:name] == 'department_name'
    handler_method = "process_#{field[:domtype]}"
    safe_send(handler_method, field) if respond_to?(handler_method)
    field
  end

  # department_name will be autocomplete field in case of MSP
  def process_department_field(field)
    field[:value] = I18n.t('company_name') if msp_enabled?
    field.merge!(fetch_config('department_config_hash'))
  end

  def process_dropdown(field)
    resolve_dropdown_field_choices(field)
  end

  def process_nested_field(field)
    return unless field[:name] == 'category'
    category_field = Workspace.current.ticket_fields.category_field
    field[:value] = category_field.label
    field[:id] = category_field.id
    field[:field_type] = category_field.field_type
    field[:action] = 'set_custom_field'
    special_case = [['--', I18n.t('any_val.any_value')], ['', I18n.t('none')]]
    field[:choices] = category_field.nested_choices_with_special_case(special_case)
    field[:nested_fields] = nested_fields(category_field)
  end

  def process_autocompelete(field)
    field[:data_url] = fetch_autocomplete_url(field[:name])
  end

  def process_autocompelete_select(field)
    field[:data_url] = fetch_autocomplete_url(field[:name])
    field[:multiple] = true
    add_init_selection(field) if action.eql?(:edit)
  end

  def fetch_autocomplete_url(field_name)
    case field_name
    when 'from_email'
      search_autocomplete_requesters_path
    when 'workspace_id'
      search_autocomplete_workspaces_path
    when 'departments'
      '/api/_/search/autocomplete/departments'
    when 'location'
      '/api/_/search/autocomplete/locations'
    end
  end

  def add_init_selection(field)
    field[:init_selection] = []

    ids = extract_ids(field)
    return if ids.empty?

    field[:init_selection] = fetch_init_selection(field[:name], ids)
  end

  def extract_ids(field)
    filter = filter_data.find { |f| f[:name] == field[:name] }
    filter&.dig(:value)&.map(&:to_i) || []
  end

  def fetch_init_selection(field_name, ids)
    case field_name
    when 'workspace_id'
      fetch_workspace_init_selection(ids)
    when 'departments'
      get_init_selection(:departments, ids)
    when 'location'
      get_init_selection(:locations, ids)
    else
      []
    end
  end

  def fetch_workspace_init_selection(ids)
    current_account.workspaces_from_cache.filter_map { |ws| WorkspaceBlueprint.render_as_hash(ws, view: :autocomplete) if ids.include?(ws.display_id) }
  end

  def get_init_selection(model, ids)
    include_workspace = Workspace.current.global_workspace?
    entity_metadata_for_record_ids(model, ids, blueprint_options: {include_workspace_data: include_workspace}).values
  end

  def fetch_config(name)
    WorkspaceStrategies::Helpers::SupervisorRules.fetch(name)
  end
end
