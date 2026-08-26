# frozen_string_literal: true
module BusinessRules::Constants

  DESCRIPTION_HTML = 'description_html'

  USER_TYPE = {
    agent: 1,
    requester: 2,
    both: 3
  }

  FORM_TYPE = {
    new_form: 1,
    edit_form: 2,
    both: 3
  }

  MSP_CONTACT_FIELDS = %w(location_id email first_name job_title time_zone language vip_user)
  USER_ASSOCIATION_FIELDS = %w(role_ids group_ids requester_group_ids department_ids reporting_manager_id)
  MSP_SUPPORTED_USER_ASSOCIATION_FIELDS = %w(role_ids group_ids requester_group_ids department_ids reporting_manager_id can_see_all_tickets_from_this_client)

  ACTIONS = %w(show hide enable disable mandate unmandate)
  EXPLICIT_BR_ACTION_VALIDATION = %w(add_service_item edit_service_item add_child_ticket)
  TASK_BR_ACTIONS = %w(add_task edit_task delete_task)
  META_FIELDS = %w(requester_id department_id department_ids responder_id reporting_manager_id department reporting_manager)
  LOOKUP_FIELDS = %w(requesters assets agents departments all_users locations vendors itam_assets itam_devices itam_resources itam_business_services)
  DROPDOWN_FIELDS = %w(default_ticket_type default_source default_status default_urgency default_impact default_priority default_group default_agent default_department default_category custom_dropdown custom_multi_select_dropdown nested_field default_risk default_change_type default_workspace)
  USER_MODULES = %w(current_user requester requested_for)
  EVALUATE_ON_VALUES = %w(current_user requester requested_for)
  MODULE_TYPE = {
    ticket: 1,
    service_request: 2,
    problem: 3,
    change: 4,
    release: 5,
    ticket_task: 6,
    change_task: 7,
    problem_task: 8
  }

  STATE = {
    draft: 1,
    inactive: 2,
    active: 3,
    deleted: 4
  }

  RULE_TYPE = {
    client_side: 1,
    server_side: 2,
    both: 3
  }

  RULE_FILTER = {
    client_side: [RULE_TYPE[:client_side], RULE_TYPE[:both]],
    server_side: [RULE_TYPE[:server_side], RULE_TYPE[:both]],
    both: RULE_TYPE[:both]
  }

  USER_TYPES = USER_TYPE.stringify_keys.keys
  FORM_TYPES = FORM_TYPE.stringify_keys.keys
  STATES = STATE.stringify_keys.keys
  MODULE_TYPES = MODULE_TYPE.stringify_keys.keys
  RULE_TYPES = RULE_TYPE.stringify_keys.keys
  MODULE_TYPE_BY_KEY = MODULE_TYPE.invert

  NONE = 0x0

  FLAGS = {
    is_reversible: 0x1,
    is_validation: 0x2,
    has_default_form_action: 0x4,
    has_move_form_action: 0x8,
    flag5: 0x10, # 16 as hexadecimal
  }

  BR_ACTION_FLAG_MAPPING = {
    "move" => FLAGS[:has_move_form_action],
    "default" => FLAGS[:has_default_form_action]
  }.freeze

  MOVE_FORM_ACTION_SUPPORTED_MODULES = [MODULE_TYPE[:ticket], MODULE_TYPE[:change], MODULE_TYPE[:problem]].freeze

  MAX_LENGTH_DESC = 1024
  DIGIT_PREFIX = 'cd_'

  ADD_SERVICE_ITEM = "add_service_item"
  EDIT_SERVICE_ITEM = "edit_service_item"
  ADD_CHILD_TICKET = "add_child_ticket"
  ADD_TASK = "add_task"
  EDIT_TASK = "edit_task"
  DELETE_TASK = "delete_task"

  WHITELISTED_ATTRIBUTES = %w( email )
  BLACKLISTED_CONDITIONS = %w( description )
  WHITELISTED_ACTIONS = %w( subject email )
  USER_WHITELISTED_FIELDS = %w( description address department reporting_manager )
  MAX_ACTIVE_RULES = 250;
  MAX_ACTIVE_SR_RULES = 25
  SUPPORTED_ASSOCIATIONS = {"Helpdesk::Attachment" => "attachment_ids"}
  SUPPORTED_PARENTS = ["Helpdesk::Ticket"]
  MOVE_FORM_ACTION = "move"
  DEFAULT_FORM_ACTION = "default"
  MOVE_ENTITY_WS_FIELD = 'move_entity_ws'

  BLACKLISTED_CHANGE_FIELDS_TYPES = %w(default_description).freeze

  MOBILE_FIELDS_PROPERTIES_TO_SKIP = {
    ticket_properties: [],
    ticket_fields: %w(config_item_ids tags),
    ticket_fields_edit: %w(description_html attachment_ids)
  }

  DEFAULT_STATUS_RULE_CONDITION = {
    actor: :agent,
    page: :both,
    condition: {
      'all' => [{
        'name' => 'status',
        'value' => [ ::Ticket::TicketField::TicketStatus::RESOLVED.to_s, ::Ticket::TicketField::TicketStatus::CLOSED.to_s ],
        'operator' => 'includes',
        'evaluate_on' => 'ticket'
      }]
    },
    reverse: true,
    validation: false
  }

  UI_ONLY_COND_FIELDS = { system: %w(portal) }

  DROPDOWN_FIELD_TYPES = {
    1 => :dropdown,
    2 => :nested_dropdown,
    3 => :multiselect_dropdown,
    4 => :lookup,
    5 => :multiselect_lookup
  }

  DROPDOWN_FIELD_TYPES_BY_VALUE = DROPDOWN_FIELD_TYPES.invert
  VALIDATE_PARAMS = [:name, :module_type, :user_type, :form_type, :rule_type, :is_reversible, :is_validation, :description, :state, :item_id, :type, condition_data: {}, action_data: {}]
  VALIDATE_PARAMS_WITH_WORKSPACE = [:name, :module_type, :user_type, :form_type, :rule_type, :is_reversible, :is_validation, :description, :state, :item_id, :type, :workspace_id, condition_data: {}, action_data: {}]

  # If any key/value is added/updated in the LOOKUP_CLASS_MAPPER constant, update in components/itil_business_rule/lib/itil_business_rule/instance_management/constants.rb file as well
  LOOKUP_CLASS_MAPPER = {
    department_id: :"Itil::Department",
    department_ids: :"Itil::Department",
    responder_id: :User,
    requester_id: :User,
    reporting_manager_id: :User,
    group_id: :Group,
    group_ids: :Group,
    location: :"Cmdb::Location",
    location_id: :"Cmdb::Location",
    agent_id: :User,
    user_id: :User,
    owner_id: :User,
    requested_catalog_items: :"Catalog::Item",
    source: :"Helpdesk::TicketSource",
    status: :"Helpdesk::TicketStatus",
    role_ids: :Role,
    all_users: :"User",
    requesters: :"User",
    agents: :"User",
    departments: :"Itil::Department",
    locations: :"Cmdb::Location",
    assets: :"Cmdb::ConfigItem",
    requester_group_ids: :"Itil::RequesterGroup",
    requester_group_id: :"Itil::RequesterGroup",
    vendors: :"Itil::Vendor"
  }

  ITAM_LOOKUP_CLASS_MAPPER = {
    itam_assets: 'Asset',
    itam_devices: 'Device',
    itam_resources: 'Resource',
    itam_business_services: 'BusinessApp'
  }.freeze
end
