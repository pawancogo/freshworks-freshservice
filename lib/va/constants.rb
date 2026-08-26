module Va::Constants
  
  OPERATOR_TYPES = {
    email: %w(is is_not contains does_not_contain),
    text: %w(is is_not contains does_not_contain starts_with ends_with),
    checkbox: %w(selected not_selected),
    action: %w(done not_done),
    choicelist: %w(is is_not),
    number: %w(is is_not),
    decimal: %w(is is_not),
    hours: %w(is greater_than less_than),
    nestedlist: %w(is),
    greater: %w(greater_than),
    object_id: %w(is is_not),
    date_time: %w(during),
    date: %w(is is_not greater_than less_than),
    number_for_contacts: %w(is is_not greater_than less_than),
    numeric: %w(is is_not greater_than less_than),
    listArray: %w(includes_any),
    belongs_to: %w(belongs_to),
    multi_select_text: %w(is is_not contains does_not_contain starts_with ends_with includes does_not_include),
    multi_select_choicelist: %w(is is_not includes does_not_include),
    multi_select_object_id: %w(is is_not includes does_not_include),
    multi_select_belongs_to: %w(belongs_to includes does_not_include),
    freddy_suggest: %w(thanks_note not_a_thanks_note),
    multi_dropdown: %w(includes_any does_not_include is_empty is_not_empty),
    reader_multi_select_choicelist: %w(is is_not includes does_not_include is_empty is_not_empty),
    dropdown: %w(includes_any does_not_include)
  }

  # New values should be added at the end only, as adding in between can cause issue with mapping the previously saved values
  WF_AGGREGATE_CONDITIONS = {
    work_item: [
      [1, 'admin.workflow.aggregate_conditions.work_items.all_items'],
      [2, 'admin.workflow.aggregate_conditions.common_conditions.at_least_one'],
      [3, 'admin.workflow.aggregate_conditions.common_conditions.at_most_one'],
      [4, 'admin.workflow.aggregate_conditions.work_items.specific_items'],
      [5, 'admin.workflow.aggregate_conditions.work_items.no_items']
    ],
    pull_request: [
      [1, 'admin.workflow.aggregate_conditions.pull_requests.all_items'],
      [2, 'admin.workflow.aggregate_conditions.common_conditions.at_least_one'],
      [3, 'admin.workflow.aggregate_conditions.common_conditions.at_most_one'],
      [4, 'admin.workflow.aggregate_conditions.pull_requests.specific_items'],
      [5, 'admin.workflow.aggregate_conditions.pull_requests.no_items']
    ]
  }

  KEY_PRESENT = 'present'

  WF_OPERATOR_TYPES = OPERATOR_TYPES.merge({
      :text        => [ "is", "is_not", "contains", "does_not_contain", "any_of", "none_of", "starts_with", "ends_with", "is_empty", "is_not_empty"],
      :hours       => [ "is", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty" ],
      :numeric     => [ "is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty" ],
      :number_for_contacts => ["is", "is_not", "greater_than", "less_than","greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty"],
      :association_list_array => ["is_included", "is_not_included"],
      listArray: %w[includes_any does_not_include],
      positive_list_array: %w[includes_any],
      text_array: %w(any_of none_of),
      reader: %w[is_empty is_not_empty],
      multi_dropdown_operators: %w(includes does_not_include is_empty is_not_empty),
      multi_dropdown: %w(includes_any does_not_include is_empty is_not_empty),
      association: %w[is_empty is_not_empty],
      date: { relative_values: %w(exactly_ago exactly_away atleast_ago atleast_away not_exactly_ago not_exactly_away not_atleast_ago not_atleast_away), dynamic_values: %w(is is_not greater_than less_than greater_than_or_eql less_than_or_eql is_empty is_not_empty) },
      text_with_list: %w(is is_not contains does_not_contain any_of none_of starts_with ends_with includes_any does_not_include)
  })

  # New values should be added at the end only, as adding in between can cause issue with mapping the previously saved values
  CI_CHECK_STATUS_CHOICES = [
    [1, 'admin.workflow.ci_check.passed'],
    [2, 'account.custom_ssl.status.failed']
  ]

  CF_OPERATOR_TYPES = {
    "custom_dropdown" => "choicelist",
    "custom_checkbox" => "checkbox",
    "custom_number"   => "number",
    "custom_decimal"  => "decimal",
    "nested_field"    => "nestedlist",
    "default_category" => "nestedlist",
    "custom_multi_select_dropdown" => "multi_dropdown",
    "custom_multi_lookup" => "multi_dropdown",
    "custom_lookup" => "multi_dropdown"
  }

  CF_WF_OPERATOR_TYPES = {
    "custom_dropdown" => "multi_select_choicelist",
    "custom_checkbox" => "checkbox",
    "custom_number"   => "numeric",
    "custom_decimal"  => "numeric",
    "nested_field"    => "nestedlist",
    "default_category" => "nestedlist",
    "custom_lookup_bigint" => "multi_dropdown_operators",
    "custom_multi_select_dropdown" => "multi_dropdown",
    "custom_multi_lookup" => "multi_dropdown",
    "custom_lookup" => "multi_dropdown",
    "custom_date" => "date",
    "custom_attachment" => "association"
  }

  CF_CUSTOMER_TYPES = {
    "custom_dropdown"     => "choicelist",
    "custom_checkbox"     => "checkbox",
    "custom_number"       => "number_for_contacts",
    "custom_url"          => "text",
    "custom_phone_number" => "text",
    "custom_paragraph"    => "text",
    "custom_date"         => "date",
    "custom_decimal"      => "decimal"
  }

  CF_WF_CUSTOMER_TYPES = {
    "custom_dropdown"     => "multi_select_choicelist",
    "custom_checkbox"     => "checkbox",
    "custom_number"       => "number_for_contacts",
    "custom_url"          => "text",
    "custom_phone_number" => "text",
    "custom_paragraph"    => "text",
    "custom_date"         => "date"
  }

  def self.operator_list
    @operator_list ||= {}
    @operator_list[I18n.locale] ||= {
      is:                     'is',
      is_not:                 'is_not',
      done:                   'done',
      not_done:               'not_done',
      contains:               'contains',
      does_not_contain:       'does_not_contain',
      starts_with:            'starts_with',
      ends_with:              'ends_with',
      is_empty:               'admin.workflow.is_empty',
      is_not_empty:           'admin.workflow.is_not_empty',
      any_of:                 'admin.workflow.any_of_words',
      none_of:                'admin.workflow.none_of_words',
      between:                'between',
      between_range:          'between_range',
      selected:               'selected',
      not_selected:           'not_selected',
      less_than:              'less_than',
      greater_than:           'greater_than',
      greater_than_or_eql:    'admin.workflow.greater_than_or_eql',
      less_than_or_eql:       'admin.workflow.less_than_or_eql',
      during:                 'during',
      includes_any:           'dispatch.includes_any',
      belongs_to:             'dispatch.belongs_to',
      in:                     'in',
      includes:               'includes',
      does_not_include:       'does_not_include',
      thanks_note:            'is',
      not_a_thanks_note:      'is_not',
      is_included:            'admin.workflow.is_included',
      is_not_included:        'admin.workflow.is_not_included',
      exactly_ago:            'admin.workflow.exactly_ago',
      exactly_away:           'admin.workflow.exactly_away',
      atleast_ago:            'admin.workflow.atleast_ago',
      atleast_away:           'admin.workflow.atleast_away',
      not_exactly_ago:        'admin.workflow.not_exactly_ago',
      not_exactly_away:       'admin.workflow.not_exactly_away',
      not_atleast_ago:        'admin.workflow.not_atleast_ago',
      not_atleast_away:       'admin.workflow.not_atleast_away',
      is_any_value:           'js_translations.filter_component.operators.is_any_value',
      relative_values:        'js_translations.filter_component.operators.relative_values',
      dynamic_values:         'js_translations.filter_component.operators.dynamic_values',
      for:                    'js_translations.filter_component.operators.for',
      is_in_the_range:        'between'
    }.transform_values { |v| I18n.t(v) }
  end

  AUTOMATIONS_MAIL_NAME = "System"

  AVAILABLE_LOCALES = I18n.available_locales_with_name.map{ |a| a.reverse }

  AVAILABLE_TIMEZONES = ActiveSupport::TimeZone.all.map { |time_zone| [time_zone.name.to_sym, time_zone.to_s] }
  # Workflow Business objects
  META_ATTR = %w(owner_id asset group_id department_id requester_id requested_catalog_items locations asset_types physical_subtypes cabs cab custom_object) # asset_type_id is the advanced itam field
  UPDATED_DOM_TYPE = %w(text paragraph number decimal)
  BO_DOM_TYPE = { custom_number: :NUMBER, custom_dropdown: :DROPDOWN, custom_text: :TEXT, nested_field: :SECTION, custom_date: :DATE, custom_multi_lookup: :AUTO_COMPLETE, custom_lookup: :AUTO_COMPLETE }
  COMMON_DD_TYPE = %w(priority status)
  USER_CUSTOM_TEXT_DOM = %i(custom_phone_number custom_url custom_paragraph)
  BO_USER_AUTOCOMPLETE = %w(email name reporting_manager_id)
  BO_ITIL_AUTOCOMPLETE = %w(owner_id group_id department_id)
  BO_SR_AUTOCOMPLETE = %w(requested_catalog_items requested_for sr_custom_fields)
  ABSOLUTE_OPERATORS = %w(is greater_than less_than greater_than_or_eql less_than_or_eql)

  def self.bo_itil_auto_complete
    %w(owner_id group_id department_id) | associated_itam_entity_ids
  end

  def self.bo_tckt_auto_complete
    %w(responder_id group_id department_id wf_reporting_manager wf_department_head) | associated_itam_entity_ids
  end

  def self.associated_itam_entity_ids
    Account.current.itam_powered_from_device42? ? %w(associated_d42_asset_ids associated_d42_device_ids associated_d42_resource_ids associated_d42_business_service_ids) : %w(associated_asset_ids)
  end

  def self.impacted_service_id
    Account.current.itam_powered_from_device42? ? %w(impacted_d42_business_service_ids) : %w(impacted_service_ids)
  end

  def self.bo_itil_text
    %w(description subject)
  end

  def self.bo_tckt_text
    %w(from_email to_emails) | bo_itil_text
  end

  def self.bo_tckt_number
    %w(inbound_count outbound_count) | associated_itam_entity_ids
  end

  def self.bo_tkt_dd
    %w(ticket_type source) | COMMON_DD_TYPE
  end

    def self.bo_problem_dd
    %w(impact) | COMMON_DD_TYPE
  end

  def self.bo_change_dd
    %w(impact change_type risk) | COMMON_DD_TYPE
  end

  def self.bo_change_number
    associated_itam_entity_ids | impacted_service_id
  end

  def self.bo_problem_number
    associated_itam_entity_ids
  end

  def self.bo_release_dd
    %w(release_type) | COMMON_DD_TYPE
  end

  def self.bo_release_number
    associated_itam_entity_ids
  end

  def self.bo_tckt_impact_urgency
    %w(impact urgency) | bo_tkt_dd
  end

  def self.bo_section
    %w(category)
  end

  def self.bo_task_text
    %w(title description)
  end

  def self.bo_task_number
    associated_itam_entity_ids
  end

  def self.bo_task_auto_complete
    %w(notify_before owner_id group_id)
  end

  def self.bo_task_date
    %w(due_date planned_start_date planned_end_date planned_effort)
  end

  def self.ci_check_status
    Va::Constants::CI_CHECK_STATUS_CHOICES.map { |id, status| [id, I18n.t(status)] }.compact
  end

  READER_OPERATOR_BY_FIELD_TYPE = {
    'custom_text' => 'text',
    'custom_paragraph' => 'text',
    'custom_number' => 'numeric',
    'custom_date' => 'date',
    'custom_date_time' => 'date_time',
    'custom_dropdown' => 'reader_multi_select_choicelist',
    'custom_lookup_bigint' => 'multi_dropdown_operators',
    'nested_field' => 'nestedlist'
  }

  READER_DOM_BY_FIELD_TYPE = {
    'custom_text' => 'text',
    'custom_paragraph' => 'paragraph',
    'custom_number' => 'number',
    'custom_dropdown' => 'dropdown',
    'custom_date' => 'date',
    'custom_date_time' => 'date_time',
    'custom_lookup_bigint' => 'autocomplete_multiple_select',
    'nested_field' => 'nested_field'
  }

  READER_HANDLER_BY_FIELD_TYPE = {
    'custom_text' => :text,
    'custom_paragraph' => :text,
    'custom_number' => :numeric,
    'custom_dropdown' => :dropdown,
    'custom_lookup_bigint' => :text_array,
    'nested_field' => :nested_field,
    'custom_date' => :date,
    'custom_date_time' => :date
  }

  SUBFLOW_HANDLER_BY_FIELD_TYPE = {
    'custom_text' => :text,
    'custom_paragraph' => :text,
    'custom_number' => :numeric,
    'custom_dropdown' => :dropdown,
    'custom_lookup_bigint' => :text_array,
    'nested_field' => :nested_field,
    'custom_date' => :date,
    'custom_date_time' => :date,
    'dropdown' => :dropdown
  }

  READER_LOOKUP_FIELD_DATA_URLS = {
    'asset' => '/cmdb/items/itil_dialog_search.json',
    'requester' => '/search/autocomplete/requesters.json',
    'agent' => '/search/autocomplete/itil_agents.json',
    'department' => '/search/autocomplete/departments.json',
    'service_item' => '/search/autocomplete/catalog_items.json',
    'group' => '/search/autocomplete/agent_groups.json',
    'cab' => '/search/autocomplete/cabs.json',
    'custom_object' => '/search/autocomplete/custom_objects.json',
    'asset_type' => '/api/_/itam/assettype/autocomplete/',
    'physical_subtype' => '/api/_/itam/physicalsubtype/autocomplete/'
  }

  ANY_NONE_CHOICES = [
    {'id' => '--', 'value' => '--'},
    {'id' => '', 'value' => ''}
  ]

  LOG_TYPE = {
    process_execution: 1,
    special_event: 2,
    freddy_suggest: 3
  }

  BO_RECORDS = 'bo_records'
  OBJECT_RECORDS = 'bo_records_data'

  WF_LOOKUP_CLASS_MAPPER = {
    responder_id: :User,
    owner_id: :User,
    group_id: :Group,
    send_approval_mail: :User,
    send_email_to: :User,
    add_a_cc: :User,
    wf_reporting_manager: :User,
    wf_department_head: :User,
    reporting_manager_id: :User,
    acknowledged_by_id: :User,
    send_email_to_agent: :User,
    send_email_to_group: :Group,
    location: :"Cmdb::Location",
    requested_catalog_categories: :"Catalog::Category",
    requested_catalog_items: :"Catalog::Item",
    requested_parent_catalog_item: :"Catalog::Item",
    requested_parent_catalog_category: :"Catalog::Category",
    source: :"Helpdesk::TicketSource",
    agent_id: :User,
    user_id: :User,
    last_updated_user_id: :User,
    created_user_id: :User,
    department_id: :"Itil::Department",
    department_name: :"Itil::Department",
    dept_ids: :"Itil::Department",
    location_id: :"Cmdb::Location",
    product: :"Itil::Product",
    vendor: :"Itil::Vendor",
    domain: :"Itil::Domain",
    ci_type_id: :"Cmdb::CiType",
    requested_item_added: :"Catalog::Item",
    wf_requester_groups: :"Itil::RequesterGroup",
    requester_group_id: :"Itil::RequesterGroup",
    agent_group_id: :Group,
    add_watcher: :User,
    add_itil_watcher: :User,
    associated_asset_ids: :"Cmdb::ConfigItem",
    impacted_service_ids: :"Cmdb::ConfigItem",
    locations: :"Cmdb::Location",
    requesters: :User,
    requester_id: :User,
    agents: :User,
    all_users: :User,
    assets: :"Cmdb::ConfigItem",
    departments: :"Itil::Department",
    cab_group_id: :"Itil::Cab",
    author_id: :User,
    last_updated_source_id: :User
  }

  WF_LOOKUP_MAPPER_BY_NAME = {
    department_name: :"Itil::Department",
  }
end
