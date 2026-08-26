# frozen_string_literal: true
module Sandbox::ModelConstants

  PK_LESS_MODEL_CONFIG = {
    "Helpdesk::UserAccess": [:user_id, :access_id],
    "Helpdesk::GroupAccess": [:group_id, :access_id]
  }

  # MODEL_NON_SYNCABLE_COLUMNS = {
  #     :User => %i(last_login_at current_login_at last_login_ip current_login_ip login_count failed_login_count)
  # }

  JSON_MODEL_LIST ={
      "StateMachine::StateFlow" => %i(condition_data state_list state_properties),
      "StateMachine::StateTransition" => %i(entry_criteria action_data),
      "BusinessRule" => %i(rule_data),
      "BusinessCalendar" => %i(condition_data),
      "BusinessCalendarPolicy" => %i(data),
      "IntelligentAssignment::Policy" => %i(data)
  }

  SERIALIZE_COLUMN_MAP = {
      "Itil::CustomFormField" => ["field_options"],
      "Helpdesk::TicketField" => ["field_options"]
  }

  MODEL_NOT_NULL_MAP = {
    "User": %i(persistence_token)
  }

  MODEL_FILTER_COLUMNS = {
      :User => %w(perishable_token last_request_at persistence_token last_login_at current_login_at
                  last_login_ip current_login_ip login_count failed_login_count last_seen_at
                  external_id text_uc01),
      "Cmdb::Location": %w(user_id),
      'Itil::Vendor': %w(user_id),
      'Itil::Product': %w(depreciation_id),
      "UserEmail": %w(perishable_token),
      "Agent": %w(active_since available points scoreboard_level_id),
      "Itil::Department": %w(prime_user_id),
      "Catalog::Item": %w(version service_form_id serialized_form product_id ci_type_id),
      "AccountAdditionalSettings": %w(flags),
      "StateMachine::StateFlow": %w(condition_data_value),
      "Group": %w(ocs_schedule_id),
      "WorkspacePrivilege": %w(privilege_scope),
      "ContactField": %w(user_field_group_id old_column_name),
      "ContactFieldData": %w(cf_text_blob text_blob_ref),
      "Itil::Cab": %w(ocs_schedule_id),
      "Helpdesk::Tag": %w(deleted)
  }

  SUPPORTED_ATTACHMENTS = %w(Catalog::Item DocumentTemplate)

  SYNC_IGNORE_LIST = ["Features::Feature", "PasswordPolicy", "AccountAdditionalSettings", "ChatSetting", "Survey", "DayPassConfig", "ScoreboardLevel"]

  # FIELD_MODEL_LIST = %w(ContactField Helpdesk::TicketField Itil::CustomFormField Helpdesk::Section)
  LABEL_MODEL_LIST = %w(ContactField Helpdesk::TicketField Itil::CustomFormField Helpdesk::Section Cmdb::CiType Cmdb::CiTypeField Cmdb::NestedField)
  DATA_COLUMN_MODEL_LIST = %w(Workflow::WorkflowNode Workflow::WorkflowEvent)
  INHERIT_COLUMN_NAME = "type"
  MODEL_WITH_INHERIT_COLUMN = %w(Features::Feature Group Itil::CustomFormField)

  DATA_MODEL_COLUMN_MAPPER = {
    "Workflow::WorkflowNode" => :data,
    "Workflow::WorkflowEvent" => :data
  }

  USER_MODEL = "User"
  AGENT_MODEL = "Agent"
  GROUP_MODEL = "Group"
  USER_EMAIL_MODEL = "UserEmail"
  USER_ROLE_MODEL = "UserRole"
  STATE_FLOW_MODEL = "StateMachine::StateFlow"
  STATE_TRANSITION_MODEL = "StateMachine::StateTransition"
  REQ_GROUP_MODEL = "Itil::RequesterGroup"
  AGENT_GROUP_MODEL = "AgentGroup"
  HELPDESK_TAG_MODEL = "Helpdesk::Tag"
  ITIL_ATTACHMENT_MODEL = "Itil::Attachment"
  DOCUMENT_TEMPLATE_MODEL = "DocumentTemplate"
  DOCUMENT_ATTACHMENT_MODEL = "Itil::DocumentTemplateAttachment"
  ATTACHMENT_MODELS = %w(Itil::Attachment Itil::DocumentTemplateAttachment)

  # FIELD RELATED CONSTANTS
  CONTACT_FIELD_MODEL = "ContactField"
  CONTACT_FIELD_CHOICE_MODEL = "ContactFieldChoice"
  CONTACT_FIELD_CHOICE_MODEL_SYM = CONTACT_FIELD_CHOICE_MODEL.to_sym
  CONTACT_FIELD_DATA_MODEL = "ContactFieldData"
  FIELD_TYPE = "field_type"
  FIELD_NAME_COLUMN = "name"
  FLEXI_FIELD_COLUMN = "flexifield_alias"
  TICKET_FIELD_MODEL = "Helpdesk::TicketField"
  TICKET_SOURCE_MODEL = "Helpdesk::TicketSource"
  ITIL_FIELD_MODEL = "Itil::CustomFormField"
  TICKET_NESTED_MODEL = "Helpdesk::NestedTicketField"
  ITIL_NESTED_MODEL = "Itil::NestedField"
  FLEXI_FIELD_DEF_MODEL = "FlexifieldDefEntry"
  FLEXI_FIELD_MODEL = "FlexifieldDef"
  SHARED_PL_MODEL = "Itil::SharedPicklistValue"
  HELPDESK_PL_MODEL = "Helpdesk::PicklistValue"
  ITIL_PL_MODEL = "Itil::PicklistValue"
  TICKET_STATUS_MODEL = "Helpdesk::TicketStatus"
  ITIL_STATUS_MODEL = "Itil::Status"
  ITIL_PROBLEM_MODEL = "Itil::ProblemField"
  ITIL_CHANGE_MODEL = "Itil::ChangeField"
  ITIL_RELEASE_MODEL = "Itil::ReleaseField"
  ITIL_CHANGE_PLANNING = "Itil::ChangeAnalysisField"
  HELPDESK_SECTION_MODEL = "Helpdesk::Section"
  CATALOG_ITEM_MODEL = "Catalog::Item"
  CATALOG_CATEGORY_MODEL = "Catalog::Category"
  DEPARTMENT_FORM_MODEL = "DepartmentForm"
  DEPARTMENT_FIELDS = "Department Fields"
  ITIL_DEPARTMENT_MODEL = "Itil::Department"
  DEPARTMENT_FORM_FIELD_DATA_MODEL = "DepartmentFormFieldData"
  CATALOG_ITEM_FIELD_MODEL = "Catalog::ItemField"
  CATALOG_NESTED_FIELDS_MODEL = "Catalog::NestedField"
  CATALOG_ADDITIONAL_ITEM_MODEL = "Catalog::AdditionalItem"
  CATALOG_ITEM_PICKLIST_VALUES_MODEL = "Catalog::ItemPicklistValue"
  CATALOG_ITEM_VISIBILTY_MODEL = 'Catalog::GroupVisibility'
  SERVICE_CATALOG_SHARED_FIELD_MODEL = "ServiceCatalog::ReferenceFormField"
  SERVICE_CATALOG_SHARED_FIELD_CHOICE_MODEL = "ServiceCatalog::ReferenceFormFieldChoice"
  CMDB_CI_TYPE_MODEL = 'Cmdb::CiType'
  CMDB_CI_TYPE_FIELD_MODEL = 'Cmdb::CiTypeField'
  CMDB_CI_TYPE_FIELD_VALUES_MODEL = 'Cmdb::CiTypeFieldValues'
  CMDB_CONFIG_ITEM_MODEL = 'Cmdb::ConfigItem'
  CMDB_CI_LEVEL0_FIELD_MODEL = 'Cmdb::CiLevel_0Field'
  CMDB_CI_LEVEL1_FIELD_MODEL = 'Cmdb::CiLevel_1Field'
  CMDB_CI_LEVEL2_FIELD_MODEL = 'Cmdb::CiLevel_2Field'
  CMDB_CI_LEVEL3_FIELD_MODEL = 'Cmdb::CiLevel_3Field'
  CMDB_CI_LEVEL4_FIELD_MODEL = 'Cmdb::CiLevel_4Field'
  CMDB_NESTED_FIELD_MODEL = 'Cmdb::NestedField'
  CMDB_PL_MODEL = 'Cmdb::PicklistValue'
  ITIL_PRODUCT_MODEL = 'Itil::Product'
  ITIL_VENDOR_MODEL = 'Itil::Vendor'
  ITIL_PRODUCT_VENDOR_MODEL = 'Itil::ProductVendor'
  ITIL_DOMAIN = 'Itil::Domain'
  SURVEY = 'Survey'
  CATALOG_ITEM_MODEL_SYM = CATALOG_ITEM_MODEL.to_sym
  BUSINESSCALENDAR_MODEL = 'BusinessCalendar'
  BUSINESS_CALENDAR_POLICY_MODEL = 'BusinessCalendarPolicy'
  BUSINESSRULE_MODEL = 'BusinessRule'
  SLA_POLICY_MODEL = 'Helpdesk::SlaPolicy'
  OLA_POLICY_MODEL = 'Helpdesk::OlaPolicy'
  TICKET_FIELD_WS_MAPPING = 'Helpdesk::TicketFieldWsMapping'
  TICKET_PICKLIST_WS_MAPPING = 'Helpdesk::FieldChoiceWsMapping'
  ITIL_FILED_WS_MAPPING = 'Itil::CustomFormFieldWsMapping'
  ITIL_PICKLIST_WS_MAPPING = 'Itil::FieldChoiceWsMapping'
  ASSIGNMENT_POLICY_MODEL = 'IntelligentAssignment::Policy'
  # Workflow Related constants
  WORKFLOW_NODE_MODEL = "Workflow::WorkflowNode"
  WORKFLOW_EVENT_MODEL = "Workflow::WorkflowEvent"
  WORKFLOW_MODEL = "Workflow::WfBase"
  ITIL_CREDENTIAL_MODEL = "Itil::Credentials"
  CONFIG_MODEL = "Config::Config"
  SERVICE_FORM_MODEL = 'ServiceForm'
  IT_TASK_FORM_MODEL = 'Itil::ItTaskForm'
  FEATURE_MODEL = 'Features::Feature'

  CMDB_CONFIG_FIELD_DATA = %w(cmdb/ci_level_0_field cmdb/ci_level_1_field cmdb/ci_level_2_field cmdb/ci_level_3_field cmdb/ci_level_4_field)

  TRUNCATABLE_MODEL_LIST = ["User", FEATURE_MODEL, "Itil::DepartmentUser", CONFIG_MODEL, "Itil::RequesterGroup", "Helpdesk::Tag", 'BusinessRule', 'WorkspacePrivilege', WORKFLOW_MODEL, 'Cmdb::ConfigItem', TICKET_SOURCE_MODEL]
  IGNORE_TRUNCATE_DIFF = [WORKFLOW_MODEL]

  NEST_MOD_MAP = {
      "Helpdesk::PicklistValue": ["sub_picklist_values"],
      "Itil::PicklistValue": ["sub_picklist_values"],
      "Catalog::ItemPicklistValue": ["sub_picklist_values"],
      "Helpdesk::NestedTicketField": ["flexifield_def_entry"],
      'Catalog::ItemField': %w(nested_fields picklist_values),
      'Cmdb::PicklistValue': %w(sub_picklist_values)
  }

  NEST_MOD_CLASS_MAP = {
    CATALOG_ITEM_FIELD_MODEL.to_sym => [CATALOG_NESTED_FIELDS_MODEL, CATALOG_ITEM_PICKLIST_VALUES_MODEL],
    CMDB_CI_TYPE_FIELD_MODEL.to_sym => [CMDB_CI_TYPE_FIELD_VALUES_MODEL, CMDB_NESTED_FIELD_MODEL, CMDB_PL_MODEL],
    CMDB_CONFIG_ITEM_MODEL.to_sym => [CMDB_CI_LEVEL0_FIELD_MODEL, CMDB_CI_LEVEL1_FIELD_MODEL, CMDB_CI_LEVEL2_FIELD_MODEL, CMDB_CI_LEVEL3_FIELD_MODEL, CMDB_CI_LEVEL4_FIELD_MODEL]
  }

  # hash containing models as values for the parent of their parent model
  SUPER_PARENT_DEPENDENCIES = {
    CMDB_CI_TYPE_MODEL => [CMDB_CI_TYPE_FIELD_VALUES_MODEL, CMDB_NESTED_FIELD_MODEL, CMDB_PL_MODEL]
  }

  NEST_MOD_PARENT_CLASS_FOR_TRANSACTION = {
    CATALOG_NESTED_FIELDS_MODEL => CATALOG_ITEM_MODEL,
    CATALOG_ITEM_PICKLIST_VALUES_MODEL => CATALOG_ITEM_MODEL
  }

  CATALOG_ITEM_TRANSACTION_MODELS = [CATALOG_ITEM_MODEL, CATALOG_ITEM_FIELD_MODEL, CATALOG_NESTED_FIELDS_MODEL, CATALOG_ADDITIONAL_ITEM_MODEL, CATALOG_ITEM_PICKLIST_VALUES_MODEL, CATALOG_ITEM_VISIBILTY_MODEL]

  CI_TYPE_FIELD_TRANSACTION_MODELS = [CMDB_CI_TYPE_FIELD_MODEL, CMDB_NESTED_FIELD_MODEL]

  PICKLIST_MODELS = [HELPDESK_PL_MODEL, ITIL_PL_MODEL]

  PICKLIST_DISPLAY_ID_MODELS = [SHARED_PL_MODEL, PICKLIST_MODELS].flatten

  STATUS_MODEL = [TICKET_STATUS_MODEL, ITIL_STATUS_MODEL, CMDB_CI_TYPE_FIELD_VALUES_MODEL]

  FIELD_TRANSFORM_MODELS = [FLEXI_FIELD_DEF_MODEL, HELPDESK_PL_MODEL, ITIL_PL_MODEL, ITIL_FIELD_MODEL, ITIL_NESTED_MODEL]

  FIELD_NEST_MAP = {
      TICKET_FIELD_MODEL => TICKET_NESTED_MODEL,
      ITIL_FIELD_MODEL => ITIL_NESTED_MODEL
  }
  VALUE_COLUMN_MODELS = [PICKLIST_MODELS, TICKET_SOURCE_MODEL, CMDB_PL_MODEL].flatten

  TICKET_FIELD_COLUMN_MAPPING = {
    "text"         => Import::CustomField::CHAR_DROP_DOWN_LIMIT,
    "dropdown"     => Import::CustomField::CHAR_DROP_DOWN_LIMIT,
    "number"       => Import::CustomField::NUMBER_FIELDS_LIMIT,
    "checkbox"     => Import::CustomField::CHECKBOX_FIELDS_LIMIT,
    "date"         => Import::CustomField::DATE_FIELDS_LIMIT,
    "paragraph"    => Import::CustomField::TEXT_FIELDS_LIMIT,
    "decimal"      => Import::CustomField::DECIMAL_FIELDS_LIMIT,
    "dropdown_blank" => Import::CustomField::CHAR_DROP_DOWN_LIMIT,
    "content" => Import::CustomField::NON_FLEXI_LIMITS[:custom_content],
    "multi_select" => Import::CustomField::MS_FIELD_LIMIT,
    "lookup"       => Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup]
  }

  NEW_TICKET_FIELD_COLUMN_MAPPING = {
    'text'           => Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard],
    'dropdown'       => Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown],
    'number'         => Import::CustomField::NUMBER_FIELDS_LIMIT,
    'checkbox'       => Import::CustomField::CHECKBOX_FIELDS_LIMIT,
    'date'           => Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date],
    'paragraph'      => Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard],
    'decimal'        => Import::CustomField::DECIMAL_FIELDS_LIMIT,
    'dropdown_blank' => Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown],
    'content'        => Import::CustomField::NON_FLEXI_LIMITS[:custom_content],
    'multi_select'   => Import::CustomField::MS_FIELD_LIMIT,
    'lookup'         => Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup]
  }

  ITIL_FIELD_COLUMN_MAPPING = {
      "text"         => Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT,
      "dropdown"     => Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT,
      "number"       => Itil::CustomFormField::NUMBER_FIELDS_LIMIT,
      "checkbox"     => Itil::CustomFormField::CHECKBOX_FIELDS_LIMIT,
      "date"         => Itil::CustomFormField::DATE_FIELDS_LIMIT,
      "paragraph"    => Itil::CustomFormField::TEXT_FIELDS_LIMIT,
      "decimal"      => Itil::CustomFormField::DECIMAL_FIELDS_LIMIT,
      "dropdown_blank" => Itil::CustomFormField::CHAR_DROP_DOWN_LIMIT,
      "content" => Import::CustomField::NON_FLEXI_LIMITS[:custom_content],
      "multi_select" => Import::CustomField::MS_FIELD_LIMIT,
      "lookup" => Import::CustomField::NON_FLEXI_LIMITS[:custom_lookup]
  }

  ITIL_MOD_FIELD_MAP = {
      :problem => ITIL_PROBLEM_MODEL,
      :change => ITIL_CHANGE_MODEL,
      :release => ITIL_RELEASE_MODEL,
      :change_analysis => ITIL_CHANGE_PLANNING
  }

  ITIL_FIELD_MOD_MAP = ITIL_MOD_FIELD_MAP.invert

  STATUS_TYPE_MAP = {
      ITIL_PROBLEM_MODEL => :problem_status,
      ITIL_CHANGE_MODEL => :change_status,
      ITIL_RELEASE_MODEL => :release_status
  }

  DEPENDENT_JSON_COLUMN_MAP = {
      "Workflow::WfBase".underscore => %i(additional_config),
      "Workflow::WorkflowEvent".underscore => %i(data additional_config),
      "Workflow::WorkflowNode".underscore => %i(data additional_config),
      "Config::Config".underscore => %i(config)
  }

  # Unique Attributes for Sandbox Supported Modules - Array of (array of attributes)
  # <b> Format for - Model with single/composite unique constraint. </b>
  # {
  #   <Model Name1>: [[<attr1>], [<attr2>]] <i> attr1 and attr2 are individual unique keys</i>
  #   <Model Name2>: [[<attr4>]]
  #   <Model Name3>: [[<attr5>, <attr6]] <i> attr5 and attr5 are composite unique keys</i>
  # }
  #
  # <b> Format for - Model with multiple composite unique constraints.</b>
  # {
  #   <Model Name>: [[<attr1>, <attr2>] , [<attr3>, <attr4>], [attr5]]
  # }
  #
  UNIQUE_MODEL_DATA = {
      User: [[:email], [:name, :string_uc02, :helpdesk_agent], [:single_access_token]],
      Agent: [[:user_id]],
      UserEmail: [[:email]],
      Role: [[:name]],
      UserRole: [[:user_id, :role_id, :scope]],
      ContactField: [[:name, :contact_form_id]],
      "Cmdb::Location": [[:ancestry, :name]],
      DepartmentForm: [[:name, :label]],
      FlexifieldDef: [[:name]],
      "Helpdesk::TicketStatus": [[:name]],
      Group: [[:name, :type]],
      AgentGroup: [[:user_id, :group_id]],
      "Helpdesk::SlaPolicy": [[:name, :parent_entity, :policy_type]],
      "Helpdesk::OlaPolicy": [[:name, :parent_entity, :policy_type]],
      "Itil::Department": [[:name]],
      "Catalog::Item": [[:name, :category_id, :deleted]],
      "Catalog::GroupVisibility": [[:item_id, :group_id, :group_type]],
      "Catalog::Category": [[:name]],
      "Helpdesk::TicketField": [[:name], [:default_source]],
      "Helpdesk::NestedTicketField": [[:name]],
      "Helpdesk::Section": [[:label]],
      "Itil::CustomFormField": [[:name, :type]],
      "Itil::SharedPicklistValue": [[:value, :shareable_id, :shareable_type]],
      "Helpdesk::TicketSource": [[:value]],
      "Catalog::ItemField": [[:item_id, :name]],
      'Cmdb::CiType': [[:name]],
      'Cmdb::CiTypeField': [[:name, :ci_type_id]],
      'Cmdb::CiTypeFieldValues': [[:name, :ci_type_field_id]],
      'Cmdb::NestedField': [[:name]],
      'Cmdb::PicklistValue': [[:value, :pickable_id, :pickable_type]],
      "StateMachine::StateFlow": [[:status, :name, :parent_id]],
      "StateMachine::StateTransition": [[:state_flow_id, :transition_name]],
      'Itil::Product': [[:name]],
      'Itil::Vendor': [[:name]],
      'Itil::Domain': [[:name, :domain_source]],
      "Workflow::WfBase": [[:name, :module_id, :status]],
      "Itil::RequesterGroup": [[:name]],
      "Itil::DepartmentUser": [[:user_id, :department_id]],
      "Itil::Status": [[:custom_field_type, :name]],
      BusinessRule: [[:name, :module_type]],
      "Helpdesk::Tag": [[:name]],
      "Itil::BusinessObject": [[:title, :field_name]],
      "Itil::Credentials": [[:name]],
      BusinessCalendar: [[:name]]
  }

  DEPENDENT_MODEL_MAP = {
      "Agent": %w(User UserRole UserEmail),
      "Helpdesk::TicketField": %w(FlexifieldDefEntry)
  }

  # Handler class name
  FIELD_HANDLER_CLASS = "Field"
  STATEFLOW_HANDLER_CLASS = "StateFlow"
  CATALOG_ITEM_HANDLER_CLASS = "CatalogItem"
  CI_TYPE_HANDLER_CLASS = "CiType"
  CI_TYPE_FIELD_HANDLER_CLASS = "CiTypeField"
  BUSINESS_OBJECT_HANDLER_CLASS = 'BusinessObject'
  SLA_POLICY_HANDLER_CLASS = 'SlaPolicy'
  OLA_POLICY_HANDLER_CLASS = 'OlaPolicy'
  ASSIGNMENT_POLICY_HANDLER_CLASS = 'AssignmentPolicy'
  REQUESTER_GROUP_HANDLER_CLASS = 'RequesterGroup'
  CONFIG_ITEM_HANDLER_CLASS = "ConfigItem"

  # Module name as in diff hash
  STATE_FLOW_SYMBOL = :"state_machine/state_flow"
  STATE_TRANS_SYMBOL = :"state_machine/state_transition"
  CATALOG_ITEM_SYMBOL = :"catalog/item"
  DEPARTMENT_FORM_SYMBOL = :department_form
  CATALOG_CATEGORY_SYMBOL = :"catalog/category"
  ITIL_DEPARTMENT_SYMBOL = :"itil/department"
  ITIL_DEPARTMENT_USERS_SYMBOL = :"itil/department_user"
  CMDB_CI_TYPE_SYMBOL = :"cmdb/ci_type"
  CMDB_CONFIG_ITEM_SYMBOL = :"cmdb/config_item"
  ITIL_PRODUCT_VENDOR_SYMBOL = :"itil/product_vendor"
  WORKFLOW_SYMBOL = :"workflow/wf_base"
  WORKFLOW_EVENT_SYMBOL = :'workflow/workflow_event'
  WORKFLOW_NODE_SYMBOL = :'workflow/workflow_node'
  BUSINESS_RULE_SYMBOL = :"business_rule"
  SERVICE_FORM_SYMBOL = :"service_form"
  CATALOG_ITEM_FIELD_SYMBOL = :"catalog/item_field"
  SERVICE_CATALOG_SHARED_FIELD_SYMBOL = :"service_catalog/reference_form_field"
  LEGO_RECORD = :"lego/lego_record"
  HELPDESK_SLA_POLICY_SYMBOL = :"helpdesk/sla_policy"

  # Lego constants
  LEGO_MODELS = ['Itil::BusinessObject', 'Lego::LegoRecord']

  GLOBAL_MODELS_WITH_WORKSPACE_ID = ['Itil::RequesterGroup']

  WORKSPACE_MODEL = 'Workspace'
  BUSINESS_OBJECT_MODEL = 'Itil::BusinessObject'
  OBJECT_RECORDS_MODEL = 'Lego::LegoRecord'
  BUSINESS_OBJECT_MODEL_SYM = BUSINESS_OBJECT_MODEL.to_sym
  OBJECT_RECORDS_MODEL_SYM = OBJECT_RECORDS_MODEL.to_sym

  BUSINESS_OBEJCT_UNDERSCORE = BUSINESS_OBJECT_MODEL.underscore.to_sym
  BUSINESS_OBJECT_UNDERSCORE_STR = BUSINESS_OBJECT_MODEL.underscore
  OBJECT_RECORDS_UNDERSCORE = OBJECT_RECORDS_MODEL.underscore.to_sym
  OBJECT_RECORDS_UNDERSCORE_STR = OBJECT_RECORDS_MODEL.underscore

  # formserv contants.
  FORMSERV_MODELS = ["DepartmentForm", "Catalog::Item", "ServiceForm"]
  FORMSERV_FILTER_COLUMNS = %i(account_id docId version coll_id prod_id form_id)
  FORMSERV_MODELS_WITH_SCHEMA = ["Catalog::Item"]
  ITEM_FIELD_DELETED_IDENTIFIER = '$sb_deleted$'
  STRINGYFY_COLUMNS = {
    CATALOG_ITEM_MODEL => %w(cost)
  }
  CONFLICT_FILTER_COLUMNS = %w(position)
  SAFEBUFFER_COLUMNS = {
    CATALOG_ITEM_MODEL => %i(placeholder label),
    SERVICE_FORM_MODEL => %i(placeholder label)
  }
  FORMSERV_FIELD_LEVEL_FILTER_COLUMNS = %i(account_id)

  FORMSERV_FIELD_CHOICES_FILTER_COLUMNS = %i(account_id)
  CATALOG_ADDITIONAL_ITEM_SYMBOL = :"catalog/additional_item"

  MODEL_CONSTANTS_FOR_MAPPER = {
    CATALOG_ITEM_SYMBOL => {
      :item_type => Catalog::ItemConstants::ITEM_TYPE_BY_KEY,
      :visibility => Catalog::ItemConstants::VISIBILITY_NAMES_BY_KEY
    },
    'agent': {
      license_type: {1 => 'It', 2 => 'Business'}
    },
    CMDB_CONFIG_ITEM_SYMBOL => {
      impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_CHOICES,
      usage_type: Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY
    }
  }

  IT_TASK_PARENT_MODULE = FormService::Constants::FORM_MODULES.slice(:ticket_task, :problem_task, :change_task, :release_task).values
  CATALOG_ITEM_OLD_DESCRIPTION_PATTERN = /class='fixture-sitem'/
  CATALOG_ITEM_NEW_DESCRIPTION_PATTERN = "class=\"fixture-sitem\""
  DIFF_MANIPULATION_LIST = {
    "user" => [:crypted_password, :password_salt, :privileges],
    "role" => [:privileges]
  }
  DIFF_IGNORE_LIST ={
    "agent" => [:points, :active_since, :business_calendar_id],
    "user" => [:text_uc01, :crypted_password, :password_salt, :last_seen_at, :active, :business_calendar_id],
    "user_email" => [:verified],
    "contact_field" => [:position],
    "contact_field_data"=> [:text_uc02],
    "group" => [:workspace_id],
    "cmdb/location"=> [:ancestry_depth],
    "itil/problem_field"=> [:field_options],
    "itil/change_field"=> [:field_options],
    "itil/release_field"=> [:field_options],
    "workflow/wf_base" => [:last_updated_user_id],
    "helpdesk/tag" => [:tag_uses_count],
    "helpdesk/sla_policy" => [:policy_type, :parent_entity],
    "helpdesk/ola_policy" => [:policy_type, :parent_entity],
    "state_machine/state_flow" => [:last_updated_user_id],
    "itil/business_object" => [:last_updated_user_id, :name, :prefix],
    "business_calendar" => [:position],
    'itil/credentials' => [:last_updated_by]
  }

  LOOKUP_FIELD_MAP = {
      all_users: "User",
      requesters: "User",
      agents: "User",
      departments: "Itil::Department",
      locations: "Cmdb::Location",
      assets: "Cmdb::ConfigItem"
  }

  NON_FLEXI_FIELD_TYPES = %w(custom_multi_select_dropdown custom_multi_lookup custom_lookup custom_content)

  SOFT_DELETE_MODULES = [BUSINESSCALENDAR_MODEL]

  FORMSERV_ID_BASED_RESOLUTION_MODULES = [CATALOG_ITEM_SYMBOL]

  def self.new_ticket_field_limits(type = :standard)
    field_limits = NEW_TICKET_FIELD_COLUMN_MAPPING.dup
    field_limits.merge!('paragraph' => Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][type]) if type.eql?(:special)
    field_limits
  end
end
