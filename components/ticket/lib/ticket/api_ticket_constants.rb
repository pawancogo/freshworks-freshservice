module Ticket::ApiTicketConstants
  # ControllerConstants

  ARRAY_FIELDS = %w(tags cc_emails attachments).freeze
  HASH_FIELDS = ['custom_fields'].freeze
  COMPLEX_FIELDS = ARRAY_FIELDS | HASH_FIELDS
  CHANGE_INITIATED_BY_TICKET_FIELD = [change_initiated_by_ticket: {}]
  CHANGE_INITIATING_TICKET_FIELD = [change_initiating_ticket: {}]
  CHANGES_INITIATED_BY_TICKET_FIELD = [changes_initiated_by_ticket: {}]
  CHANGES_INITIATING_TICKET_FIELD = [changes_initiating_ticket: {}]
  RESOLUTION_NOTES_FIELD = %w(resolution_notes).freeze

  ADMIN_SUPPORTED_FIELDS = %w(created_at updated_at resolved_at closed_at).freeze

  ASSOCIATE_CI_HASH_FIELD = [associate_ci: {}]
  ASSOCIATE_CI_SCALAR_FIELD = [:associate_ci]

  CREATE_FIELDS = %w(description due_by email_config_id fr_due_by group_id priority
                     email phone requester_id name assets impacted_services urgency impact category sub_category item_category
                     responder_id source status subject type department_id
                  ).freeze | [problem:{}] | ARRAY_FIELDS | HASH_FIELDS | CHANGE_INITIATED_BY_TICKET_FIELD | CHANGE_INITIATING_TICKET_FIELD

  APPLY_WORKSPACE_FIELDS = CREATE_FIELDS

  MIGRATION_FIELDS = %w(created_at updated_at import_id)

  TICKET_STATES_ATTRIBUTES = %w(pending_since resolved_at closed_at
                                first_assigned_at assigned_at status_updated_at).freeze

  MIGRATION_CREATE_FIELDS = CREATE_FIELDS | MIGRATION_FIELDS | TICKET_STATES_ATTRIBUTES

  DUE_BY_VALS = %w(fr_due_by due_by)

  TICKET_ADDITIONAL_PERMITTED_FIELDS = %i(query_hash only cache fallback advanced_query_hash)

  TICKET_ASSIGNED_ATTRIBUTES = %w(first_assigned_at assigned_at)

  TICKET_RESOLVED_ATTRIBUTES = %w(resolved_at status_updated_at)

  TICKET_CLOSED_ATTRIBUTES = %w(closed_at resolved_at status_updated_at)

  TICKET_PENDING_ATTRIBUTES = %w(pending_since status_updated_at sla_timer_stopped_at)

  TICKET_STATE_ATTRIBUTES = TICKET_ASSIGNED_ATTRIBUTES | TICKET_RESOLVED_ATTRIBUTES | TICKET_CLOSED_ATTRIBUTES | TICKET_PENDING_ATTRIBUTES

  DATETIME_ATTRIBUTES = %w(pending_since resolved_at closed_at first_assigned_at
                           assigned_at  updated_at created_at)

  UPDATE_FIELDS = %w(description due_by email_config_id fr_due_by group_id priority
                     email phone requester_id name assets impacted_services associate_problem_id urgency impact category
                     sub_category item_category responder_id source status subject type department_id
                  ).freeze | ARRAY_FIELDS | HASH_FIELDS | CHANGE_INITIATED_BY_TICKET_FIELD

  TICKET_PRIVATE_API_UPDATE_FIELDS = %i(disable_notification summary freddy_message_id response_suggested)

  PROPERTIES_FIELDS = UPDATE_FIELDS

  UPDATE_TICKET_PROPERTIES_FIELDS = UPDATE_FIELDS | %w(workspace_id)

  WORKLOAD_MANAGEMENT_FIELDS = %w(planned_start_date planned_end_date planned_effort)

  WORKSPACE_FIELD = %w(workspace_id)

  INC_EDIT_FIELDS = %w(subject description requester_id department_id attachment_ids cloud_attachments shared_attachments).freeze
  SR_REQUESTED_FOR_FIELDS = %w(requested_for_id requested_for_email).freeze
  SR_EDIT_FIELDS = INC_EDIT_FIELDS | SR_REQUESTED_FOR_FIELDS
  INCIDENT_UPDATE_FIELDS = [problem: {}] | CHANGE_INITIATING_TICKET_FIELD
  DEX_ASSET_FIELDS = %w(dex_asset_name)
  SHOW_DEX_FIELDS = %w(show_dex_fields)
  ATTACHMENT_FIELDS = %w(attachments cloud_attachments shared_attachments).freeze

  MIGRATION_UPDATE_FIELDS = UPDATE_FIELDS | (DATETIME_ATTRIBUTES - ["created_at"])
  SHOW_FIELDS = ['include']
  ALLOWED_INCLUDE_PARAMS = %w(tags conversations requester stats problem assets impacted_services change related_tickets requested_for department feedback changes onboarding_context offboarding_context ticket_attachments skill journey_requests journey_data)
  PRIVATE_INCLUDE_PARAMS = %w(responder phone ticket_status similar_ticket_meta)
  ALLOWED_PRIVATE_INCLUDE_PARAMS = ALLOWED_INCLUDE_PARAMS | PRIVATE_INCLUDE_PARAMS

  SIDE_LOADING = %w(requester stats tags requested_for department created_by onboarding_context offboarding_context skill)
  SIDE_LOADING_PRIVATE_API = SIDE_LOADING + %w(ticket_states ticket_status responder group itil_ticket multi_select_values ticket_additional_data workspace xla_score)
  INCLUDE_PRELOAD_MAPPING = { 'stats' => :ticket_states, 'requester' => :requester_only_fetch_name, 'requested_for' => { itil_ticket: :requested_for_user }, 'onboarding_context' => :onboarding_data, 'offboarding_context' => :offboarding_data, 'feedback' => :survey_result, 'ticket_status' => :ticket_status, 'xla_score' => :xla_detail }.freeze
  QUICK_ACTION_INCLUDE_PARAMS = ['stats']
  ORDER_TYPE = ::Ticket::TicketsFilter::SORT_ORDER_FIELDS.map(&:first).map(&:to_s).freeze
  ORDER_BY = ::Ticket::TicketsFilter::SORT_FIELDS.map(&:first).map(&:to_s) - ['priority']
  DEFAULT_ORDER_BY = ::Ticket::TicketsFilter::DEFAULT_SORT
  DEFAULT_ORDER_TYPE = ::Ticket::TicketsFilter::DEFAULT_SORT_ORDER
  VALIDATABLE_DELEGATOR_ATTRIBUTES = %w(group_id responder_id department_id
                                        email_config_id custom_field requester_id
                                        status priority source urgency impact ticket_type category sub_category item_category).freeze
  PRIORITIES = TicketConstants::PRIORITY_TOKEN_BY_KEY.keys.freeze
  URGENCIES = TicketConstants::URGENCY_TOKEN_BY_KEY.keys.freeze
  IMPACTS = TicketConstants::IMPACT_TOKEN_BY_KEY.keys.freeze
  SOURCES = TicketConstants::SOURCE_KEYS_BY_TOKEN.except(:onboarding, :offboarding).values.freeze
  DEFAULT_CATEGORY_FIELDS = [:category, :sub_category, :item_category]
  PICKLIST_FIELD_TYPES = %w(custom_multi_select_dropdown custom_dropdown nested_field nested_child).freeze
  VALIDATE_ACTIONS = ["create"].deep_freeze

  PIPE_CREATE_FIELDS = CREATE_FIELDS | %w( pending_since created_at updated_at )
  PIPE_UPDATE_FIELDS = UPDATE_FIELDS | %w( pending_since created_at updated_at )

  UPDATE_ASSET_FIELDS = %w(item_ids item_id cmdb_req_id asset_type).freeze
  UPDATE_ASSET_ROUTES = [:associate_assets, :associate_impacted_services, :replace_asset].freeze
  ALL_ASSET_ROUTES = (UPDATE_ASSET_ROUTES | [:associated_assets]).freeze
  FD_FIELDS = CREATE_FIELDS | %I(fd_ticket_id)

  PROMOTE_DEMOTE_FIELDS = %w(type).freeze

  TICKET_ASSOCIATION_FIELDS = {
    requester: [
      { name: 'requester_vip', field_type: 'default_requester_vip' },
      { name: 'requester_location_id', field_type: 'default_requester_location_id' },
      { name: 'requester_department_ids', field_type: 'default_requester_department_ids' },
      { name: 'requester_requester_group_ids', field_type: 'default_requester_requester_group_ids' }
    ]
  }.deep_freeze

  TICKET_ASSOCIATION_ASSETS_FIELDS = {
    associated_assets: [
      { name: 'associated_assets', field_type: 'default_associated_assets' },
      { name: 'associated_asset_types', field_type: 'default_associated_asset_types' },
      { name: 'associated_asset_managed_bys', field_type: 'default_associated_asset_managed_bys' },
      { name: 'associated_asset_managed_by_groups', field_type: 'default_associated_asset_managed_by_groups' }
    ],
    impacted_services: [
      { name: 'impacted_services', field_type: 'default_impacted_services' },
      { name: 'impacted_services_types', field_type: 'default_impacted_services_types' },
      { name: 'impacted_services_managed_bys', field_type: 'default_impacted_services_managed_bys' },
      { name: 'impacted_services_managed_by_groups', field_type: 'default_impacted_services_managed_by_groups' }
    ]
  }.deep_freeze

  TICKET_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS = {
    associated_inventory: [
      { name: 'associated_itam_ci_managed_bys', field_type: 'default_associated_itam_ci_managed_bys' },
      { name: 'associated_itam_ci_managed_by_groups', field_type: 'default_associated_itam_ci_managed_by_groups' },
      { name: 'associated_itam_category', field_type: 'default_associated_itam_category'}
    ],
    impacted_itam_services: [
      { name: 'impacted_itam_services_managed_bys', field_type: 'default_impacted_itam_services_managed_bys' },
      { name: 'impacted_itam_services_managed_by_groups', field_type: 'default_impacted_itam_services_managed_by_groups' },
      { name: 'impacted_itam_business_services', field_type: 'default_impacted_itam_business_services'},
      { name: 'impacted_itam_business_services_types', field_type: 'default_impacted_itam_business_services_types'}
    ]
  }.deep_freeze

  TICKET_ASSOCIATION_WORKSPACE_FIELDS = {
    workspace: [{
      name: 'workspace_state',
      field_type: 'default_workspace_state'
    }]
  }.deep_freeze

  TICKET_ASSOCIATION_SERVICE_ITEM_FIELDS = {
    service_item: [
      { name: 'catalog_item_ids', field_type: 'default_catalog_item_ids' },
      { name: 'catalog_category_ids', field_type: 'default_catalog_category_ids' }
    ]
  }.deep_freeze

  SCOPE_BASED_ON_ACTION = {
    'update'  => { deleted: false, spam: false },
    'restore' => { deleted: true },
    'destroy' => { deleted: false, spam: false },
    'resolve' => { deleted: false, spam: false }
  }.freeze

  MIN_RESPONDER_GROUPS_LENGTH = 0
  MAX_RESPONDER_GROUPS_LENGTH = 5
  MIN_RESPONDER_AGENTS_LENGTH = 0
  MAX_RESPONDER_AGENTS_LENGTH = 5

  # all_tickets is not included because it is the default filter applied.
  # monitored_by is renamed as 'watching'
  FILTER = %w( new_and_my_open watching spam deleted archived ).freeze

  ESM_TICKET_TYPES = TicketConstants::ALL_TICKET_TYPES + [TicketConstants::ALERT]

  FIELD_TYPES = Helpdesk::TicketField::FIELD_CLASS.keys.map(&:to_s).freeze
  INDEX_FIELDS = %w(filter requester_id email order_by order_type updated_since include type query_hash only requested_for_id requested_for_email workspace_id created_by).freeze
  INDEX_FILTER_FIELDS = %w(filter requester_id email updated_since ticket_type requested_for_id workspace_id created_by).freeze

  ATTRIBUTES_TO_BE_STRIPPED = %w(email phone name subject type tags cc_emails custom_fields category sub_category item_category).freeze

  CLOSED = ::Ticket::TicketField::TicketStatus::CLOSED
  RESOLVED = ::Ticket::TicketField::TicketStatus::RESOLVED
  PENDING = ::Ticket::TicketField::TicketStatus::PENDING

  # Routes that doesn't accept any params
  NO_PARAM_ROUTES = %w(restore).freeze

  # Wrap parameters args
  WRAP_PARAMS = [:ticket, exclude: [], format: [:json, :multipart_form]].freeze

  USER_PREFERENCES_TOGGLE_FIELDS = [
    :reply_translation_toggle_disabled,
    :preview_clicked,
    :has_translation_error,
    :same_language_nudge_shown
  ].freeze

  ALLOWED_CONTENT_TYPE_FOR_ACTION = {
    create: [:json, :multipart_form],
    update: [:json, :multipart_form]
  }.freeze

  TABLE_UI_COLUMNS = [
    {name: :requester, label: 'itil.ticket_fields.fields.requester_name', position: 1, selected: true, column: "requester_id", association: :requester_only_fetch_name},
    {name: :ticket_subject, label: 'ticket_fields.fields.subject', position: 2, selected: true, column: "subject",fixed: true}, 
    {name: :display_id, label: 'ticket_fields.fields.subject', position: 2, selected: true, column: "display_id", sideload: true},
    {name: :state, label: 'itil.ticket_fields.fields.state', position: 3, selected: true, column: "due_by",association: :ticket_states}, 
    {name: :status, label: 'ticket_fields.fields.status', position: 4, selected: true, column: "status",association: :ticket_status},
    {name: :priority, label:'ticket_fields.fields.priority', position: 5, selected: true,column: "priority"},
    {name: :assigned_to, label: 'itil.ticket_fields.fields.assigned_to', position: 6, selected: true,column: "responder_id",association: [:responder,:group]},
    {name: :sla_status, label: 'itil.ticket_fields.fields.sla_status', position: 7, selected: false, column: "status_id,due_by",association: [:ticket_status,:ticket_states]}, 
    {name: :department_name, label:'ticket_fields.fields.department', position: 6, selected: false, association: :department, column: "itil_departments.name",
                             custom_label: 'ticket_fields.fields.department_msp', custom_label_feature: :msp_plugin},
    {name: :source, label: 'ticket_fields.fields.source', selected: false, position: 8, column: "source"},
    {name: :created_at_date, label: 'custom_reports.ticket.field.created_at_date', selected: false, position: 9, column: "created_at"},
    {name: :updated_at_date, label: 'ticket_fields.fields.last_modified', selected: false, position: 10, column: "updated_at"},
    {name: :due_date, label: 'itil.ticket_fields.fields.due_date', selected: false, position: 11, column: "due_by"},
    {name: :closed_at_date, label: 'custom_reports.ticket.field.closed_at_date', selected: false, position: 12, column: "helpdesk_ticket_states.closed_at"}
  ].freeze

  WORKLOAD_TABLE_UI_COLUMNS = [
    {name: :planned_start_date, label: 'workload-management.fields.planned_start_date', selected: false, position: 13, column: "helpdesk_schema_less_tickets.planned_start_date"},
    {name: :planned_end_date, label: 'workload-management.fields.planned_end_date', selected: false, position: 14, column: "helpdesk_schema_less_tickets.planned_end_date"},
    {name: :planned_effort, label: 'workload-management.fields.planned_effort', selected: false, position: 15, column: "helpdesk_schema_less_tickets.planned_effort"}
  ].freeze

  CATEGORY_FIELDS = [
    {name: :category, label: 'ticket_fields.fields.category', position: 13, selected: false, column: "category"},
    {name: :sub_category, label: 'ticket_fields.fields.sub_category', position: 14, selected: false, column: "sub_category"},
    {name: :item_category, label: 'ticket_fields.fields.item_category', position: 15, selected: false, column: "item_category"},
  ]

  PRIORITY_MATRIX_FIELDS = [
    {name: :impact, label: 'ticket_fields.fields.impact', selected: false, position: 16, column: "impact", constant_method: "impact_list"},
    {name: :urgency, label: 'ticket_fields.fields.urgency', selected: false, position: 17, column: "urgency", constant_method: "urgency_list"}
  ]

  TABLE_UI_FIELDS = [:name, :position, :label, :selected, :fixed, :custom_label_feature, :custom_label, :association, :default, :key, :is_sortable, :sort_key]

  SORTABLE_CUSTOM_FIELDS_TYPES = [:custom_dropdown, :custom_checkbox, :custom_decimal, :custom_number, :custom_date, :nested_field, :nested_child, :custom_lookup]

  TICKET_PERMISSION_ACTIONS = %w(list_reply_emails show update properties restore quick_assign quick_action export_activities load_miniature_ticket_details adjacent_tickets spam unspam close split_ticket drop_notifications
  record_notifications detach_asset tabs mappings field_suggestion).deep_freeze

  ALLOWED_QUICK_ASSIGN_FIELDS = ['agent', 'status', 'priority','group','agent_group'].deep_freeze
 
  MODULE_SPECIFIC_FIELDS = [
    # {name: :tags,label: I18n.t('ticket_fields.fields.tags'), selected: false, position: 16,column: "",association:  :tags}
  ]

  SELECTED_TABLE_UI_COLUMNS_AND_ASSOC = TABLE_UI_COLUMNS.each_with_object({}){|column,res| 
    next unless column[:selected]
    res[column[:name]] = [column[:column],column[:association]]}.deep_freeze
    
  NON_CUSTOM_COLUMN_NAMES = (TABLE_UI_COLUMNS + PRIORITY_MATRIX_FIELDS + CATEGORY_FIELDS + MODULE_SPECIFIC_FIELDS).each_with_object({}){|k,res|  
    res[k[:name]] = {column: k[:column]} 
    res[k[:name]][:assoc] = k[:association] if k[:association]}.deep_freeze

  TICKET_COLUMNS_LIMIT = 20
  TICKET_BULK_ACTION_LIMIT = 30
  BULK_ACTION_LIMIT = 100
  # Default Alets to shown

  FIELD_MAPPINGS = { group: :group_id, agent: :responder_id, responder: :responder_id, requester: :requester_id, email_config: :email_config_id,
                     department: :department_id, ticket_type: :type}.merge!(TicketConstants::CATEGORY_OPTIONS).freeze

  SEARCH_ALLOWED_DEFAULT_FIELDS = %w(status query).freeze

  TICKET_STATUS_MAPPING = {resolved:4, pending:3, closed:5}.freeze
  TICKET_STATUS_BY_KEY = TICKET_STATUS_MAPPING.invert.freeze

  RENDER_RESPONSE  = '/response'.freeze

  TICKET_IMPACTED_SERVICES_LIMIT = 100

  XLA_UI_COLUMN = [
    { name: :xla_score, key: :xla_score, label: 'Experience Score', selected: false, position: 22, column: 'xla_score', association: [:xla_score], default: true, is_sortable: true }
  ].freeze

  def table_ui_columns
    @@ember_table_ui_columns ||= [
      {name: :display_id, key: :display_id, label: 'Ticket ID', position: 1, selected: true, column: 'display_id', fixed: true, default: true, sideload: true, is_sortable: false},
      {name: :ticket_subject, key: :subject, label: 'Subject', position: 1, selected: true, column: 'subject', fixed: true, default: true, is_sortable: true, sort_key: :subject},
      {name: :requester, key: 'requester.name', label: 'Requester', position: 2, selected: true, column: 'requester_id', association: [:requester], fixed: true, default: true, is_sortable: true, sort_key: :requester_name},
      {name: :state, key: :state, label: 'State', position: 3, selected: true, column: 'due_by', association: [:ticket_states, :ticket_status], default: true, is_sortable: false},
      {name: :status, key: :status_name, label: 'Status', position: 4, selected: true, column: 'status', association: [:ticket_status], default: true, is_sortable: true, sort_key: :status},
      {name: :priority, key: :priority_name, label:'Priority', position: 5, selected: true, column: 'priority', default: true, is_sortable: true, sort_key: :priority},
      {name: :assigned_to, key: 'responder.name', label: 'Assigned to', position: 6, selected: true, column: 'responder_id', association: [:responder, :group], default: true, is_sortable: false},
      {name: :sla_status, key: :sla_status, label: 'Status details', position: 7, selected: false, column: 'status_id,due_by', association: [:ticket_status, :ticket_states], default: true, is_sortable: false},
      {name: :department_name, key: 'department.name', label:'Department', position: 8, selected: false, association: [:department], column: 'itil_departments.name', default: true, is_sortable: true, sort_key: :department_name},
      {name: :source, key: :source_name, label: 'Source', selected: false, position: 9, column: 'source', default: true, is_sortable: true, sort_key: :source_name},
      {name: :created_at_date, key: :created_at, label: 'Created Date', selected: false, position: 10, column: 'created_at', default: true, is_sortable: true, sort_key: :created_at},
      {name: :updated_at_date, key: :updated_at, label: 'Last Modified Date', selected: false, position: 11, column: 'updated_at', default: true, is_sortable: true, sort_key: :updated_at},
      {name: :due_date, key: :due_by, label: 'Due date', selected: false, position: 12, column: 'due_by', default: true, is_sortable: true, sort_key: :due_by},
      {name: :closed_at_date, key: :closed_at, label: 'Closed Date', selected: false, position: 13, column: 'helpdesk_ticket_states.closed_at', default: true, is_sortable: true, sort_key: :closed_date},
      {name: :approval_status, key: :approval_status, label: 'Approval Status', selected: false, position: 14, column: 'itil_tickets.approval_status', association: [:itil_ticket], default: true, is_sortable: false}
    ]
  end
  module_function :table_ui_columns

  def workload_table_ui_columns
    @@ember_workload_table_ui_columns ||= [
      {name: :planned_start_date, key: :planned_start_date, label: 'Planned Start Date', selected: false, position: 15, column: 'helpdesk_schema_less_tickets.planned_start_date', default: true, is_sortable: true, sort_key: :planned_start_date},
      {name: :planned_end_date, key: :planned_end_date, label: 'Planned End Date', selected: false, position: 16, column: 'helpdesk_schema_less_tickets.planned_end_date', default: true, is_sortable: true, sort_key: :planned_end_date},
      {name: :planned_effort, key: :planned_effort, label: 'Planned Effort', selected: false, position: 17, column: 'helpdesk_schema_less_tickets.planned_effort', default: true, is_sortable: false}
    ]
  end
  module_function :workload_table_ui_columns

  def created_by_ui_column
    @@ember_created_by_ui_column ||= [
      {name: :created_by, key: :created_by, label: 'Created by', selected: false, position: 20, column: 'helpdesk_schema_less_tickets.created_by', default: true, is_sortable: true, sort_key: :created_by_user_name}
    ]
  end
  module_function :created_by_ui_column

  def ticket_filters_v2_columns
    @@ember_ticket_filters_v2_columns ||= [
      {name: :association_type, key: 'association_type', label: 'Association type', selected: false, position: 15, column: 'association_type', association: [:itil_ticket], default: true, is_sortable: true, sort_key: :ticket_category },
      {name: :requester_location, key: 'requester.location_name', label: 'Requester Location', selected: false, position: 16, column: 'requester_location', association: [:requester], default: true, is_sortable: true, sort_key: :requester_location_name},
      {name: :requester_vip, key: 'requester.vip_user', label: 'Requester VIP', selected: false, position: 17, column: 'requester_vip', association: [:requester], default: true, is_sortable: true, sort_key: :requester_vip},
      {name: :resolved_date, key: 'stats.resolved_at', label: 'Resolved Date', selected: false, position: 18, column: 'resolved_at', association: [:stats], default: true, is_sortable: true, sort_key: :resolved_date }
    ]
  end
  module_function :ticket_filters_v2_columns

  def category_fields
    @@ember_category_fields ||= [
      {name: :category, key: :category, label: 'Category', position: 15, selected: false, column: 'category', default: true, is_sortable: true, sort_key: :category},
      {name: :sub_category, key: :sub_category, label: 'Sub-Category', position: 16, selected: false, column: 'sub_category', default: true, is_sortable: true, sort_key: :sub_category},
      {name: :item_category, key: :item_category, label: 'Item', position: 17, selected: false, column: 'item_category', default: true, is_sortable: true, sort_key: :item_category}
    ]
  end
  module_function :category_fields

  def priority_matrix_fields
    @@ember_priority_matrix_fields ||= [
      {name: :impact, key: :impact_name, label: 'Impact', selected: false, position: 18, column: 'impact', constant_method: 'impact_list', default: true, is_sortable: true, sort_key: :impact},
      {name: :urgency, key: :urgency_name, label: 'Urgency', selected: false, position: 19, column: 'urgency', constant_method: 'urgency_list', default: true, is_sortable: true, sort_key: :urgency}
    ]
  end
  module_function :priority_matrix_fields

  def skill_ui_column
    @@ember_skill_ui_column ||= [
      {name: :skill_name, key: :skill_name, label: 'Skill', selected: false, position: 21, column: 'skill_name', association: [:skill], default: true, is_sortable: false}
    ]
  end
  module_function :skill_ui_column

  def xla_ui_column
    XLA_UI_COLUMN
  end
  module_function :xla_ui_column

  def default_selected_columns
    @@default_selected_columns ||= {
      display_id: 'display_id',
      ticket_subject: 'subject',
      requester: 'requester_id',
      state: 'due_by',
      status: 'status',
      priority: 'priority',
      assigned_to: 'responder_id'
    }
  end
  module_function :default_selected_columns

  def default_column_names
    @@default_column_names ||= {
      display_id: 'display_id',
      ticket_subject: 'subject',
      requester: 'requester_id',
      state: 'due_by',
      status: 'status',
      priority: 'priority',
      assigned_to: 'responder_id',
      sla_status: 'status_id,due_by',
      department_name: 'itil_departments.name',
      source: 'source',
      created_at_date: 'created_at',
      updated_at_date: 'updated_at',
      due_date: 'due_by',
      closed_at_date: 'helpdesk_ticket_states.closed_at',
      category: 'category',
      sub_category: 'sub_category',
      item_category: 'item_category',
      impact: 'impact',
      urgency: 'urgency',
      approval_status: 'itil_tickets.approval_status',
      workspace_id: 'workspace_id',
      association_type: 'association_type',
      requester_location: 'requester_location',
      requester_vip: 'requester_vip',
      resolved_date: 'resolved_date',
      created_by: 'helpdesk_schema_less_tickets.created_by'
    }
  end
  module_function :default_column_names

  def max_email_count
    TicketConstants.max_email_count - 1
  end

  module_function :max_email_count

  def workspace_table_ui_columns
    @@ember_workspace_table_ui_columns ||= [
      {name: :workspace_id, key: :workspace_id, label: 'Workspace', selected: false, position: 20, column: 'workspace_id', association: [:workspace], default: true }
    ]
  end
  module_function :workspace_table_ui_columns

  MOVE_WS_ACTIONS = %i(move_ws move_workspace)
  CREATE_CHILD_TICKET_ACTION = 'create_child_ticket'.freeze
  CREATE_PARENT_TICKET_ACTION = 'create_parent_ticket'.freeze
end
