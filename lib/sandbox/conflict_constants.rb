# frozen_string_literal: true
module Sandbox::ConflictConstants
  include Sandbox::ModelConstants
  ITIL_CUSTOM_FIELDS = %w(itil/change_field itil/change_analysis_field itil/problem_field itil/release_field)
  FORMSERV_MODULES = %w(service_catalog catalog/item department_form itil/business_object lego/lego_record service_form)
  COLUMN_NAME = { reporting_manager: :long_uc01,
    workflow_states: :status,
    business_rule_states: :state,
    configs_requested_for: :configs
  }
  PARENT_MOD_COL = { agent: :user_id
  }
  PARENT_MOD = {
    'user_email' => 'user',
    'contact_field_data' => 'user'
  }
  CONFLICT_MAPPER = {agent: :contact_field_data}

  DEPENDENCY_CONSTANT = {
    'itil/custom_form_field': 'itil/custom_form_field_ws_mapping',
    'helpdesk/ticket_field': 'helpdesk/ticket_field_ws_mapping'
  }

  IGNORABLE_COLUMN_DIFF = {
    "workflow/workflow_node": :label,
    "workflow/workflow_event": :label
  }
  MOVE_TO_MODIFIED_MODULES = %(itil/shared_picklist_value)
  CONFLICT_REMOVABLE_MODULES = FORMSERV_MODULES + %w(catalog/item_field catalog/nested_field)

  FEILD_OPTIONS = %w[section_present visible_to_agents]
  META_FEILD_OPTIONS = %w[helptext placeholder visible_in_approvals_page conditions]

  ID_BASED_RESOLUTION = %[cmdb/ci_type_field helpdesk/ticket_source state_machine/state_flow contact_field_choice itil/attachment]
  FORMSERV_MODULES_BASIC_KEYS = %i(prod_data sandbox_data ancestor_data)
end
