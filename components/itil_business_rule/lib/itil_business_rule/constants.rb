# frozen_string_literal: true
module ItilBusinessRule
  module Constants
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
    USER_TYPES = USER_TYPE.keys
    FORM_TYPES = FORM_TYPE.keys
    STATES = STATE.keys
    MODULE_TYPES = MODULE_TYPE.keys
    RULE_TYPES = RULE_TYPE.keys
    MODULE_TYPE_BY_KEY = MODULE_TYPE.invert
    PARAMS_TO_PERMIT = [:name, :module_type, :user_type, :form_type, :rule_type, :is_reversible, :is_validation, :description, :state, :item_id, :type, :workspace_id, condition_data: {}, action_data: {}]
    MOVE_FORM_ACTION_SUPPORTED_MODULES = [MODULE_TYPE[:ticket], MODULE_TYPE[:change], MODULE_TYPE[:problem]].freeze
    MOVE_FORM_ACTION = "move"
    DEFAULT_FORM_ACTION = "default"
    MOVE_ENTITY_WS_FIELD = 'move_entity_ws'
    MAX_LENGTH_DESC = 1024
    NONE = 0x0
    FLAGS = {
      is_reversible: 0x1,
      is_validation: 0x2,
      has_default_form_action: 0x4,
      has_move_form_action: 0x8,
      flag5: 0x10
    }
    BR_ACTION_FLAG_MAPPING = {
      MOVE_FORM_ACTION => FLAGS[:has_move_form_action],
      DEFAULT_FORM_ACTION => FLAGS[:has_default_form_action]
    }.freeze
    USERS_META_FIELDS = %w(current_user requester requested_for)
    META_FIELDS = %w(requester_id department_id department_ids responder_id reporting_manager_id department reporting_manager)
    LOOKUP_FIELDS = %w(requesters assets agents departments all_users locations vendors)
    MSP_SUPPORTED_META_FIELDS = %w(location_id requester_group_ids department_ids workspace_id workspace_ids group_ids)
    META_ENTITY_FIELDS_HASH = {
      all_users: { entity_keys: %w[requesters all_users agents], options: { show_deactivated_name: true } },
      departments: { entity_keys: %w[department_id department_ids departments], options: {} },
      locations: { entity_keys: %w[location_id locations], options: {} },
      requester_groups: { entity_keys:  %w[requester_group_ids], options: {} },
      workspaces: { entity_keys: %w[workspace_id workspace_ids], options: {} }
    }
    AUTOCOMPLETE_FIELD_LIST = %w(locations all_users departments agents requesters department_id department_ids group_ids)
    TASK_MODULES = Set.new(%i[ticket_task change_task problem_task])
  end
end
