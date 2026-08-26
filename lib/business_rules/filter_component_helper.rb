# frozen_string_literal: true

module BusinessRules::FilterComponentHelper
  include LookupFields::BoLookupHelper
  include BusinessRules::Constants
  include MspContentChange
  include LookupDataHelperMethods
  include RestrictPlaceholdersMethods
  IGNORE_FIELD_LIST = {'helpdesk_sla_policy' => %w(default_status default_priority default_requester custom_paragraph custom_date default_planned_start_date default_planned_end_date default_planned_effort),
                       'sla_api_sla_policy' => %w(default_status default_priority default_requester custom_paragraph custom_date default_planned_start_date default_planned_end_date default_planned_effort default_change_window default_description default_due_by),
                       'api_ola_policy' => %w(default_status default_requester custom_paragraph custom_date default_due_by default_planned_start_date default_planned_end_date default_planned_effort default_change_window custom_url default_description),
                       'business_calendar' => %w(default_status default_requester custom_paragraph custom_date default_planned_start_date default_planned_end_date default_planned_effort), # cleanup code. remove this after migration
                       'business_calendar_policy' => %w(default_status default_requester custom_paragraph custom_date default_planned_start_date default_planned_end_date default_planned_effort default_due_by default_description),
                       'survey' => %w(default_requester default_description default_status custom_date default_planned_start_date default_planned_end_date default_planned_effort),
                       'intelligent_assignment_policy' => %w(default_description default_subject default_planned_effort default_text custom_paragraph custom_text custom_content default_planned_start_date default_planned_end_date),
                       'change_risk_management' => %w(custom_content),
                       'data_migration' => %w(default_text default_subject custom_text custom_number custom_paragraph default_description custom_content custom_decimal custom_url custom_date)}
  WORKSPACE_CONDITION_MODULES = %w(ticket change current_user current_entity problem release ticket_task_form problem_task_form change_task_form release_task_form)

  MSP_SUPPORTED_META_FIELDS = %w(location_id requester_group_ids department_ids workspace_id workspace_ids group_ids)

  AUTOCOMPLETE_FIELD_LIST = %w(locations all_users departments agents requesters department_id department_ids group_ids)

  META_ENTITY_FIELDS_HASH = {
    all_users: { entity_keys: %w[requesters all_users agents], options: { show_deactivated_name: true } },
    departments: { entity_keys: %w[department_id department_ids departments], options: {} },
    locations: { entity_keys: %w[location_id locations], options: {} },
    requester_groups: { entity_keys:  %w[requester_group_ids], options: {} },
    workspaces: { entity_keys: %w[workspace_id workspace_ids], options: {} }
    }

  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def load_meta_data(condition_data = @item.condition_data)
    @meta_data = {}
    return unless condition_data.present?
    field_value_hash = {}
    condition_array = condition_data['any'] || condition_data['all'] || []
    fetch_meta_fields.each do |field_name|
      action_array = @item.action_data['action'] || [] if @item.is_a?(BusinessRule)
      field_value_hash[field_name] = [] # initialize with empty array. Ex. {"department_id" : []}
      conditions_found = condition_array.select { |con| field_name.eql?(con['name']) || field_name.eql?(con['data_source']) }
      conditions_found.each { |con| field_value_hash[field_name].push(*con['value']) }
      action_array.select { |con| (field_name.eql?(con['name'][0]) || field_name.eql?(con['data_source'])) }.each { |con| field_value_hash[field_name].push(*con['values']) } if @item.is_a?(BusinessRule) && (LOOKUP_FIELDS.include?(field_name) || field_name === 'department_id') && action_array.present?
      field_value_hash[field_name].map!(&:to_i)
    end
    @meta_data[:meta] = {}
    load_lookup_fields field_value_hash
    module_name = condition_array.blank? ? nil : condition_array.first['evaluate_on']
    bo_lookup_meta_value if @item.is_a?(BusinessRule) || (Account.current.custom_lookup_supported_for?(module_name) && (@item.is_a?(Helpdesk::SlaPolicy) || @item.is_a?(Helpdesk::OlaPolicy) || @item.is_a?(BusinessCalendar) || @item.is_a?(BusinessCalendarPolicy) || @item.is_a?(::IntelligentAssignment::Policy) || @item.is_a?(::Policy::Ticket::XlaPolicy) || @item.is_a?(Policy::Change::RiskPolicy)))
    agent_key = field_value_hash.key?('owner_id') ? 'owner_id' : 'responder_id'
    agents = current_account.agents.where(user_id: field_value_hash[agent_key]).includes(:user).to_h { |a| [a.user_id, a.name] } if field_value_hash[agent_key].present?
    requesters = get_requesters(field_value_hash) if field_value_hash['requester_id'].present?
    managers_ids = current_account.users.where(id: field_value_hash['reporting_manager_id']).pluck(:id, :name).to_h if field_value_hash['reporting_manager_id'].present?
    catalog_items_meta = {}.tap { |h| current_account.catalog_items.order(:name).each { |c| h[c.id] = c.name } }
    catalog_items_available = {}.tap { |h| current_account.catalog_items.active.order(:name).each { |c| h[c.id] = c.name } }
    catalog_categories_meta = {}.tap { |h| current_account.catalog_categories.each { |c| h[c.id] = c.name } }
    @meta_data[:meta].merge!({requester_id: requesters, responder_id: agents, reporting_manager_id: managers_ids,
                          requested_parent_catalog_item: catalog_items_meta, requested_parent_catalog_category: catalog_categories_meta, available_catalog_items: catalog_items_available})
    @meta_data[:meta][:requester_id] = requesters
    @meta_data[:meta].merge!(approval_status: Itil::Approval::translate_approval_name_by_token(Itil::Approval::APPROVAL_NAMES_BY_KEY)) if current_account.br_system_action_enabled?
    @meta_data[:meta].merge!({workspace_id: @item&.workspace_id})
    group_details(field_value_hash['group_ids'], @meta_data[:meta]) if field_value_hash['group_ids'].present?
    populate_entity_metadata(field_value_hash)
    @meta_data[:meta]
  end

  def get_requesters(field_value_hash)
    current_account.users.where(id: field_value_hash['requester_id']).pluck(:id, :name).to_h
  end

  def populate_entity_metadata(field_value_hash)
    include_workspace_details =  Workspace.current.global_workspace? && current_account.msp?
    entity_meta_detail_hash = {}
    populate_all_meta_fields_data(field_value_hash, entity_meta_detail_hash, {include_workspace_data: include_workspace_details})
    workspace_details(field_value_hash['workspace_id'], entity_meta_detail_hash, include_workspace_details) if field_value_hash['workspace_id'].present?
    workspace_ids_details(field_value_hash['workspace_ids'], entity_meta_detail_hash, include_workspace_details) if field_value_hash['workspace_ids'].present?
    update_existing_meta_for_lookup_fields(entity_meta_detail_hash)
    @meta_data[:meta][:entity_data] = entity_meta_detail_hash
  end

  def update_existing_meta_for_lookup_fields(entity_meta_detail_hash)
    AUTOCOMPLETE_FIELD_LIST.each do |key|
      if @meta_data.key?(:meta) && entity_meta_detail_hash.key?(key.to_sym)
        @meta_data[:meta][key.to_sym] = entity_meta_detail_hash[key.to_sym].map do |key, value|
          [key, value[:name]]
        end.to_h
      end
    end
  end

  def populate_all_meta_fields_data(field_value_hash, entity_meta_detail_hash, options)
    META_ENTITY_FIELDS_HASH.each do |entity_name, entity_details|
      entity_ids = field_value_hash.values_at(*entity_details[:entity_keys]).compact.flatten.uniq
      entity_data = entity_metadata_for_record_ids(entity_name, entity_ids, blueprint_options: options.merge(entity_details[:options]))
      entity_details[:entity_keys].each do |key|
        entity_meta_detail_hash[key.to_sym] = entity_data.slice(*field_value_hash[key]) if field_value_hash[key].present?
      end
    end
  end

  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity
  # lookup fields meta data for other data sources will be populated in populate_client_info_for_meta_data_fields
  def load_lookup_fields(field_value_hash)
    @meta_data[:meta][:assets] = Account.current.config_items.where(id: field_value_hash['assets']).pluck(:id, :name).to_h if field_value_hash['assets'].present?
    @meta_data[:meta][:vendors] =  Account.current.itil_vendors.where(id: field_value_hash['vendors']).pluck(:id, :name).to_h  if field_value_hash['vendors'].present?
    return unless Account.current.itam_powered_from_device42?
    LookupFields::Constants::ITAM_DATA_SOURCES_BY_TOKEN.each_key do |key|
      values = field_value_hash[key.to_s]
      @meta_data[:meta][key.to_sym] = values.uniq if values.present?
    end
  end

  def workspace_details(workspace_ids, entity_meta_detail_hash, include_worksapce_details = false)
    workspaces = current_account.workspaces_from_cache.where(display_id: workspace_ids)
    entity_meta_detail_hash[:workspace_id] = workspaces.each_with_object({}) do |workspace, r_hash|
      ws_details = { name: workspace.name }
      ws_details[:state] = workspace.state_name if include_worksapce_details
      r_hash[workspace.display_id] = ws_details
    end
  end

  def workspace_ids_details(workspace_ids, entity_meta_detail_hash, include_worksapce_details = false)
    workspaces = current_account.workspaces_from_cache.where(display_id: workspace_ids)
    entity_meta_detail_hash[:workspace_ids] = workspaces.each_with_object({}) do |workspace, r_hash|
      ws_details = { name: workspace.name }
      ws_details[:state] = workspace.state_name if include_worksapce_details
      r_hash[workspace.display_id] = ws_details
    end
  end

  def group_details(group_ids, meta_hash)
    groups = current_account.groups.where(id: group_ids)
    meta_hash[:group_ids] = groups.each_with_object({}) do |group, g_hash|
      g_hash[group.id] = group.name
    end
  end

  def add_msp_modules(module_list)
    return unless Account.current.msp?

    module_list.concat(%w[requester])
    module_list.concat(%w[workspace]) if Workspace.current.global_workspace?
  end

  def bo_lookup_meta_value
    field_value_hash = {}
    condition_data = @item.condition_data
    condition_array = condition_data['any'] || condition_data['all'] || []
    action_array = @item.action_data['action'] || [] if @item.is_a?(BusinessRule)
    set_bo_value(action_array, field_value_hash) if action_array.present?
    set_bo_value(condition_array, field_value_hash) if condition_array.present?
    field_value_hash.each do |key, values|
      @meta_data[:meta][key] ||= {}
      @meta_data[:meta][key].merge!(bo_source_values(key.split('_').last, values).to_h)
    end
  end

  def set_bo_value(cond_array, field_value_hash)
    cond_array.select { |con| con['data_source']&.starts_with?('bo_') }.each do |con|
      record_ids = con['value'] || con['values']
      field_value_hash[con['data_source']] ||= []
      field_value_hash[con['data_source']].push(*record_ids)
    end
  end
  # rubocop:enable Metrics/AbcSize

  def fetch_meta_fields
    fields = META_FIELDS | LOOKUP_FIELDS
    Account.current.msp? ? fields | MSP_SUPPORTED_META_FIELDS : fields
  end

  def fetch_users(ids)
    user_hash = {}
    Account.current.users.where(id: ids).each { |obj| user_hash[obj.id] = obj.deactivated_name }
    user_hash
  end

  # rubocop:disable Metrics/AbcSize
  # rubocop:disable Metrics/MethodLength

  def get_requested_parent_catalog_category_choices
    {}
  end

  def should_render_requested_parent_fields(module_name)
    module_name.eql?('ticket')
  end

  def filter_component_source_data
    # Build meta-data for the filter-component for condition and action
    # @modules can have "ticket", "user" and "SR" in future
    @widget_data = []
    # load modules meta data
    @modules.each do |module_name|
      is_current_module_type_task = module_type_task?(module_name)
      module_data = load_basic_data_for_module module_name
      fields_in_module = get_fields_by_module module_name
      fields_in_module.each do |field|
        load_field_inside_module(field, module_data, module_name, is_current_module_type_task)
      end

      if @top_level_catalog_choices && Workspace.current && WorkspaceStrategies::Helpers::BusinessRule.fetch(:show_requested_parent_fields?) && should_render_requested_parent_fields(module_name)
        module_data[:choices].push(
          {name: 'requested_parent_catalog_item', label: I18n.t('catalog.list.item'), field_type: 'multiselect_choicelist',
            dom_type: 'hidden', choices: {}},
          {name: 'requested_parent_catalog_category', label: I18n.t('catalog.list.service_category'), field_type: 'multiselect_choicelist',
            dom_type: 'hidden', choices: get_requested_parent_catalog_category_choices}
        )
      end
      module_data[:choices].push({name: 'resolution_notes_data', label: I18n.t('dispatch.ticket_resolution_notes'), field_type: 'default_resolution_notes', ignore_condition: true, dom_type: 'html_paragraph', module_name: 'ticket', choices: {}}) if module_name == 'ticket' && !nscname&.eql?('intelligent_assignment_policy')
      workspace_cond_name = (module_name == 'current_user') ? 'workspace_ids' : 'workspace_id'
      module_data[:choices] << {name: workspace_cond_name, label: CustomTranslate.by_strategy('problem_fields.fields.workspace'), field_type: "ws_operator_list", dom_type: "dropdown_blank", choices: workspace_choices(module_name)} if workspace_condition_required?(module_name)
      @widget_data << module_data
    end
    # add provision for role and group.
    add_association_fields
    add_system_fields
    @response_data = @widget_data
    should_render? ? (@v1_api ? (render json: @response_data.to_json) : (render '/response')) : @response_data
  end

  def workspace_choices(module_name)
    return {} if Account.current.msp?
    workspaces = Account.current.workspaces.visible
    workspaces = Workspace.fetch_non_business_workspaces(workspaces) if module_name.eql?('change')
    workspaces = Account.current.workspaces.where(display_id: (workspaces.pluck(:display_id) - User.current.unaccessible_workspace_ids_to_user))
    workspaces.each_with_object({}) { |ws, hash| hash[ws.display_id] = RailsFullSanitizer.sanitize(ws.name) }
  end

  def workspace_condition_required?(module_name)
    Workspace.current.global_workspace? && WORKSPACE_CONDITION_MODULES.include?(module_name)
  end

  def sr_data_source(field)
    field.bo_lookup? ? field.data_source : LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] || LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
  end

  def populate_sub_condition(field, field_data)
    return field_data unless field.field_type == 'default_ticket_type' && WorkspaceStrategies::Helpers::BusinessRule.fetch(:show_requested_parent_fields?)
    field_data[:subconditions] = []
    subcond_data = {name: 'service_request', label: TicketConstants::SERVICE_REQUEST, multilevel: true, choices: []}
    subcond_data[:choices] << {name: 'requested_parent_catalog_item', label: I18n.t('catalog.list.item'), field_type: 'multiselect_choicelist', dom_type: 'hidden', choices: {}}
    subcond_data[:choices] << {name: 'requested_parent_catalog_category', label: I18n.t('catalog.list.service_category'), field_type: 'multiselect_choicelist', dom_type: 'hidden', choices: {}}
    field_data[:subconditions] << subcond_data
    field_data
  end

  def populate_nested_data(field)
    nested_levels = field.translated_nested_levels
    l2_choices_map = {}
    l3_choices_map = {}
    construct_nested_field_choice_map(field, l2_choices_map, l3_choices_map)
    nested_field_data_arr = []
    nested_levels.each_with_index do |nested_level, index|
      nested_field_data = {}
      nested_field_data[:name] = nested_level[:name]
      nested_field_data[:label] = nested_level[:label]
      nested_field_data[:field_type] = (params[:type] == 'sla_filter' || nscname&.eql?('sla_api_sla_policy')) ? 'nested_field' : 'custom_dropdown'
      nested_field_data[:dom_type] = 'dropdown_blank'
      nested_field_data[:ignore_action] = true
      choices_map = (index == 0) ? l2_choices_map : l3_choices_map
      nested_field_data[:choices] = choices_map
      nested_field_data_arr << nested_field_data
    end
    nested_field_data_arr
  end

  def alter_field_data(field, field_data)
  end

  def get_ms_column(module_name, field)
    service_request?(module_name) ? field.column_name : field.prefered_ff_col
  end

  def default_item_filters
    default_hash = [{ name: :cost, label: I18n.t('catalog.item.cost'), place_holder: I18n.t('catalog.item.cost'), dom_type: :numeric, ignore_action: true, field_type: :cost , choices: []},
     { name: :delivery_time, label: I18n.t('catalog.category.item.estimated_delivery'), field_type: :delivery_time, place_holder: I18n.t('itil.hrs').downcase,  ignore_action: true, dom_type: :numeric, choices: [] },
     { name: 'quantity', label: I18n.t('catalog.service_request.form.quantity'), dom_type: :numeric, ignore_action: true, place_holder: I18n.t('catalog.service_request.form.quantity'), field_type: :quantity, choices: [] }]
    default_hash.push(loaner_hash) if current_account.catalog_items.find(params[:item_id]).loaned?
    default_hash.flatten!
    default_hash
  end

  def loaner_hash
    [{choices: Account.current.cmdb_locations.pluck(:id, :name).to_h, data_source: nil, dom_type: 'dropdown', field_type: 'custom_dropdown', label: I18n.t('general.location'), name: 'location_id', ignore_action: true},
     {choices: [], data_source: nil, dom_type: 'date', field_type: 'custom_date', label: I18n.t('general.from'), name: 'from_date', ignore_action: true},
     {choices: [], data_source: nil, dom_type: 'date', field_type: 'custom_date', label: I18n.t('general.to'), name: 'to_date', ignore_action: true}]
  end

  def get_fields_by_module(module_name)
    case module_name
    when 'ticket', 'current_entity', 'change', 'service_request'
      filter_comp_fields
    when 'requester'
      requester_filter_fields
    when  'requested_for', 'current_user'
      user_fields.reject { |f| USER_WHITELISTED_FIELDS.include?(f.name) }
    when 'system'
      []
    when 'workspace'
      fetch_workspace_fields
    end
  end

  def fetch_workspace_fields
    workspace_form = Account.current.workspace_form_from_cache
    custom_fields = workspace_form.active_custom_fields
    email_domain_field = workspace_form.find_field_by(:name, 'email_domain')
    custom_fields.unshift(email_domain_field) if email_domain_field
    custom_fields
  end

  # overide in respective controller if needed
  def filter_comp_fields
    Workspace.current.active_ticket_fields_from_cache
  end

  def requester_filter_fields
    msp_enabled? ? fetch_contact_fields : user_fields.reject { |f| USER_WHITELISTED_FIELDS.include?(f.name) }
  end

  def get_i18_path(_field)
    'ticket_fields.fields'
  end

  def load_field_choices(field, module_name, translate = false)
    if non_user_module?(module_name)
      return [] if ignore_loading_field_choices?(field)

      return field.choices_hash(translate)
    end

    # populate user field choices
    case field.field_type
    when :default_time_zone
      Va::Constants::AVAILABLE_TIMEZONES.to_h
    when :default_language
      Va::Constants::AVAILABLE_LOCALES.to_h
    when :default_location_id
      Account.current.msp? ? [] : Cmdb::Location.pluck(:id, :name).to_h
    when :default_time_format
      field.choices.collect { |x| { x[:value] => x[:name] } }.reduce({}, :merge)
    when :custom_dropdown
      field.choices.collect { |ch| { ch[:name] => ch[:value] } }.reduce({}, :merge)
    else
      {}
    end
  end

  def load_nested_choices(field_choices)
    choice_list = {}
    field_choices.each do |field|
        key = field[:id].to_s
        value = field[:value]
        choice_list.merge!({key => value})
        load_dependent_choices choice_list, field, field[:nested_options] if(field[:nested_options].present? && field[:nested_options].is_a?(Array))
    end
    return choice_list
  end

  def load_dependent_choices(choice_list, parent_field, dependent_fields)
    dependent_fields.each do |field|
      key = [parent_field[:id], field[:id]].join(',')
      value = [parent_field[:value], field[:value]].join(' > ')
      choice_list.merge!({key => value})
      if(field[:nested_options].present? && field[:nested_options].is_a?(Array))
        field[:nested_options].each do |nested_field|
          key = [parent_field[:id], field[:id], nested_field[:id]].join(',')
          value = [parent_field[:value], field[:value], nested_field[:value]].join(' > ')
          choice_list.merge!({key => value})
        end
      end
    end
  end

  def translated_label(module_name, field)
    if !non_user_module?(module_name) || field.is_a?(Itil::ChangeAnalysisField)
      (!non_user_module?(module_name) && field.name == 'vip_user') ? I18n.t('itil.requesters.vip_user').html_safe : field.label
    elsif module_type_task?(module_name)
      field.translated_label
    elsif service_request?(module_name)
      field.content_field? ? field.translated_content_field_label : field.translated_label
    elsif module_name.eql?('workspace')
      CustomTranslate.label(field.label)
    else
      translated_ticket_label(module_name, field)
    end
  end

  def translated_ticket_label(module_name, field)
    if !service_request?(module_name) && field.is_default_field?
      if field.field_type.eql?('default_department')
        I18n.t("#{get_i18_path(field)}.#{msp_content('department')}", default: field.label)
      elsif field.is_a?(Helpdesk::TicketField) && field.custom_label?
        I18n.t("#{get_i18_path(field)}.#{(field.label.downcase)}", default: field.label).html_safe
      else
        field.get_label_name(field, module_name)
      end
    else
      if(field.field_type == 'custom_static_rich_text')
        CustomTranslate.label(field.field_options['content_name']).html_safe
      else
        CustomTranslate.label(field.label).html_safe
      end
    end
  end

  def add_association_fields
    # add requested items under current_entity
    add_requested_items if params[:modules].include?('current_entity'.freeze) && !params[:modules].include?('service_request')
    # add role and group under users
    add_agent_fields if params[:modules] & USER_MODULES
  end

  def add_system_fields
    return unless params[:modules].include?('system')

    system_module = @widget_data.detect { |m| m[:name].eql?('system') }
    return unless system_module.present?

    system_module[:choices] << {
      name: 'portal',
      label: I18n.t('js_translations.business_rules.filter_component.portal'),
      field_type: 'custom_dropdown',
      dom_type:'dropdown_blank',
      ignore_action: 'portal',
      choices: WorkspaceStrategies::Helpers::Portal.fetch(:portal_choices)
    }
  end

  def add_requested_items
    current_entity_module = @widget_data.detect { |m| m[:name].eql?('current_entity'.freeze) }
    current_entity_module[:choices] << {name: 'requested_catalog_items', label: I18n.t('ticket.requested_items'), field_type: 'multiselect_choicelist', dom_type:'dropdown_blank', choices: Account.current.catalog_items.active.pluck(:id, :name).to_h}
  end

  def user_association_fields_hash(current_module, group_id_name, include_requester_groups: false)
    ordered_hash = {}
    ordered_hash['role_ids'] = -> { { name: 'role_ids', label: I18n.t('agent.roles'), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: fetch_roles_choices } }
    ordered_hash[group_id_name] = -> { { name: group_id_name, label: ::CustomTranslate.by_strategy('admin.groups'), field_type: 'multiselect_choicelist', dom_type: 'dropdown_blank', choices: current_module.eql?('current_user') ? agent_group_hash : requester_group_hash } }
    ordered_hash['requester_group_ids'] = -> { requester_group_field_hash } if include_requester_groups
    ordered_hash['department_ids'] = -> { department_field_hash }
    ordered_hash['reporting_manager_id'] = -> { { name: 'reporting_manager_id', label: I18n.t('user.reporting_manager'), field_type: 'choicelist', dom_type: 'dropdown_blank', choices: {} } }
    ordered_hash
  end

  def add_agent_fields
    user_modules_hash = @widget_data.select { |m| USER_MODULES.include?(m[:name]) }
    requester_module_names =  %w[requester requested_for]
    user_modules_hash.each do |user_hash|
      group_id_name = (requester_module_names.include?(user_hash[:name]) ? 'requester_group_ids' : 'group_ids')
      include_requester_group = params['include']&.include?('requester_groups') || (params['include']&.include?('current_user_req_groups') && user_hash[:name] == 'current_user')
      user_fields_hash = user_association_fields_hash(user_hash[:name], group_id_name, include_requester_groups: include_requester_group)
      field_list = Account.current.msp? ? MSP_SUPPORTED_USER_ASSOCIATION_FIELDS : USER_ASSOCIATION_FIELDS
      user_fields_hash.each do |field_name, _field_details|
        user_hash[:choices] << user_fields_hash[field_name].call if field_list.include?(field_name)
      end
    end
  end

  def bundled_items(item_id)
    bundle_items = current_account.catalog_items.find(item_id)&.bundled_items(user: User.current)
    bundle_hash = {}
    bundle_items.each do |item|
      bundle_hash["bundleitem_#{item.id}"] = item.name
    end
    bundle_hash
  end

  def choice_with_id(module_name, field)
    if !service_request?(module_name) && !module_type_task?(module_name) && !module_type_workspace?(module_name)
      field_choices = ticket_module?(module_name) ? field.ws_picklist_values : field.picklist_values
      field_choices.each_with_object({}) { |c, hash| hash[c.display_id] = c.value }
    else
      field.choices.each_with_object({}) { |c, hash| hash[c.id] = c.value }
    end
  end

  def service_request?(module_name)
    return module_name.eql?('service_request') || (module_name.eql?('current_entity') && params[:modules].include?('service_request'))
  end

  def non_user_module?(module_name)
    !USER_MODULES.include?(module_name)
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:filter_component_source_data].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def fetch_contact_fields
    current_account.contact_form.contact_fields_from_cache.select do |field|
      field.custom_field? || field.name.in?(MSP_CONTACT_FIELDS)
    end
  end

  # rubocop:enable Metrics/AbcSize
  # rubocop:enable Metrics/MethodLength

  private

  def should_render?
    true
  end

  def approval_status_hash
    { name: 'approval_status',
      dom_type: 'dropdown',
      field_type: 'default_approval_status',
      label: I18n.t('custom_reports.ticket.field.approval_status'),
      module_name: 'ticket',
      choices: Itil::Approval.translate_approval_name_by_token(Itil::Approval::APPROVAL_NAMES_BY_KEY)
    }
  end

  def requester_group_field_hash
    { name: 'requester_group_ids',
      label: I18n.t('admin.groups'),
      field_type: 'multiselect_choicelist',
      dom_type: 'dropdown_blank',
      choices: requester_group_hash
    }
  end

  def department_field_hash
    { name: 'department_ids',
      label: (msp_enabled? ? I18n.t('user.department_msp') : I18n.t('user.department')),
      field_type: 'multiselect_choicelist',
      dom_type: 'dropdown_blank',
      choices: {}
    }
  end

  def agent_group_hash
    ::WorkspaceStrategies::Helpers::User.fetch('agent_group_hash')
  end

  def requester_group_hash
    return {} if Account.current.msp? # requester group will be an autocomplete fields in MSP use case
    Account.current.requester_groups.select(:id, :name).each_with_object({}) do |requester_group, requester_group_hash|
      requester_group_hash[requester_group.id] = CGI.unescapeHTML(requester_group.name)
    end
  end

  def construct_nested_field_choice_map(field, l2_choices_map, l3_choices_map)
    if field.is_a?(Catalog::ItemFormField)
      construct_choice_map_for_catalog_item_nested_field(field, l2_choices_map, l3_choices_map)
    else
      level1_choices = field.category_field? ? Account.current.category_field_choices([:sub_picklist_values]) : field.send(:level1_choices)
      level1_choices.each do |c|
        c.sub_picklist_values.each do |sl|
          l2_choices_map[sl.value] = sl.translated_value
          sl.item_picklist_values.each do |ipl|
            l3_choices_map[ipl.value] = ipl.translated_value
          end
        end
      end
    end
  end

  def construct_choice_map_for_catalog_item_nested_field(field, l2_choices_map, l3_choices_map)
    level2 = field.fields.first
    level3 = level2.fields.first
    populate_choices_map(level2, l2_choices_map)
    populate_choices_map(level3, l3_choices_map) if level3
  end

  def populate_choices_map(level, choices_map)
    level.choices.each do |choice|
      choices_map[choice.value] = level.translate_choice_value(choice_value: choice.value)
    end
  end

  def module_type_task?(module_name)
    module_name.include? 'task_form'
  end

  def module_type_workspace?(module_name)
    module_name.eql? 'workspace'
  end

  def fetch_roles_choices
    roles = Account.current.roles
    roles.where.not(role_type: Role::ROLE_TYPES[:admin_and_data]).pluck(:id, :name).to_h
  end

  def load_basic_data_for_module(module_name)
    module_data = {}
    module_data[:name] = module_name
    module_data[:label] = @label_hash[module_name]
    module_data[:multilevel] = true
    module_data[:choices] = []
    if service_request?(module_name)
      module_data[:choices] = default_item_filters
      module_data[:bundled_items] = bundled_items(params[:item_id])
    end
    module_data
  end

  def load_field_inside_module(field, module_data, module_name, is_current_module_type_task)
    return if can_current_field_be_ignored?(field, is_current_module_type_task)
    field_data = load_basic_field_data(field, module_name, is_current_module_type_task)
    field_data[:choices] = load_field_choices(field, module_name, true)
    load_cust_choices(field, field_data, module_name)
    field_data[:column_name] = get_ms_column(module_name, field) if !is_current_module_type_task && non_user_module?(module_name) && field.multi_select_field?
    fill_module_specific_field_lookup_data(field_data, field, module_name, module_data)
    populate_nested_field_data(field_data, field, module_name, is_current_module_type_task)
    push_field_in_module_data(field, field_data, module_data, module_name)
  end

  def can_current_field_be_ignored?(field, _is_current_module_type_task)
    field.deleted || (IGNORE_FIELD_LIST.key?(nscname) && IGNORE_FIELD_LIST[nscname].include?(field.field_type.to_s))
  end

  def load_basic_field_data(field, module_name, is_current_module_type_task)
    field_data = {}
    field_data[:name] = (nscname.in?(IGNORE_FIELD_LIST.keys) && !nscname.in?(%w[intelligent_assignment_policy change_risk_management]) && (field.try(:multi_select_field?) || field.try(:all_lookup_field?))) ? field.prefered_ff_col : field.field_name
    field_data[:label] = RailsFullSanitizer.sanitize(translated_label(module_name, field)) # Translated & Sanitized label
    field_data[:field_type] = determine_field_type(field, module_name)
    field_data[:dom_type] = field.name.eql?('email_domain') ? 'text' : field.dom_type
    field_data[:ignore_action] = field.field_name if !is_current_module_type_task && WHITELISTED_ACTIONS.include?(field.field_name)
    field_data[:ignore_condition] = true if Account.current.itsm_sr_new_fields? && service_request?(module_name) && field.field_type.to_s.eql?(FormService::Constants::CUSTOM_RICH_TEXT_FIELD_TYPE)
    field_data[:formula] = true if Account.current.itsm_sr_new_fields? && service_request?(module_name) && field.formula_field?
    field_data[:module_name] = module_name
    field_data
  end

  def determine_field_type(field, module_name)
    return 'custom_operator_list' if @sub_cond && field.field_type == 'default_ticket_type'
    return :custom_text if module_type_workspace?(module_name) && field.name == 'email_domain'
    return 'no_value' if Account.current.itsm_sr_new_fields? && service_request?(module_name) && field.field_type.to_s.eql?(FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE)
    field.field_type
  end

  def fill_module_specific_field_lookup_data(field_data, field, module_name, module_data)
    if service_request?(module_name)
      field_data[:data_source] = sr_data_source(field)
      field_data[:data_source_field_options] = field.field_options if LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
    elsif (module_name.eql?('ticket') || module_name.eql?('change') || module_name.eql?('current_entity')) && field.all_lookup_field?
      field_data[:data_source] = field.bo_lookup? ? field.data_source : LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
      field_data[:id] = field.id
      field_data[:column_name] = get_ms_column(module_name, field)
      module_data[:lookup_fields] ||= {}
      module_data[:lookup_fields][field_data[:name]] = field_data[:data_source]
    end
  end

  def populate_nested_field_data(field_data, field, module_name, is_current_module_type_task)
    if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type) && non_user_module?(module_name)
      nested_field_hash = service_request?(module_name) ? field.nested_catalog_picklist_value : field.api_nested_choice_display_id
      field_data[:nested_choices] = load_nested_choices nested_field_hash
      field_data[:nested_levels] = field.nested_levels.map { |x| x[:name] }
    end
    populate_sub_condition(field, field_data) if @sub_cond && !is_current_module_type_task
  end

  def push_field_in_module_data(field, field_data, module_data, module_name)
    module_data[:choices] << field_data
    alter_field_data(field, field_data)
    # populate nested fields data for ticket and current ticket (or) the exceptional category field
    if non_user_module?(module_name) &&
      Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field.field_type)
      nested_fields_data = populate_nested_data(field)
      alter_nested_field_data(nested_fields_data)
      module_data[:choices].push *nested_fields_data
    end
  end

  def alter_nested_field_data(nested_fields_data)
    # controller to override if needed
  end

  def ignore_loading_field_choices?(field)
    IGNORE_FIELD_LIST.key?(nscname) && field.field_name.eql?('responder_id')
  end

  def load_cust_choices(field, field_data, module_name)
    field_data[:cust_choices] = choice_with_id(module_name, field) if field.field_type.to_s == 'custom_dropdown' && non_user_module?(module_name)
  end
  def ticket_module?(module_name)
    return module_name.eql?('ticket') || (module_name.eql?('current_entity') && params[:modules].include?('ticket'))
  end
end
