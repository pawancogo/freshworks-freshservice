# frozen_string_literal: true
module Sandbox::Constants
  include Sandbox::ModelConstants
  include Sandbox::ReverseSync::Constants

  FILTER_COLUMNS = %w( account_id created_at updated_at api_name created_by updated_by)
  BATCH_SIZE = 200
  COMMIT_BATCH_SIZE = 3500
  UI_DIFF = "readable_diff"
  SYSTEM_DIFF = "diff"
  ANCESTOR_COMMIT_DEFAULT = "0000000000000000000000000000000000000000"
  SANDBOX_EXPIRY_DAYS = 180
  SB_EXPIRY_NOTIFICATION_DAYS = 20

  CALLBACKS_HANDLER_CLASSES = %w(Group Role Location User BusinessCalendar ContactField Field Workflow catalog_item Config RequesterGroup CiType Vendor Tag Product Department WorkspacePrivilege ConfigItem DocumentTemplate Survey WorkSchedule)
  TRANSFORMER_HANDLER_MODEL = %w(AssignmentPolicy SlaPolicy OlaPolicy ContactField ContactFieldData DepartmentFormFieldData ItilDepartmentUser Field Workflow StateFlow CatalogItem Location CiType CiTypeField Product BusinessRule BusinessObject BusinessCalendar BusinessCalendarPolicy Credentials Config WorkspacePrivilege ConfigItem DocumentTemplate)
  VALIDATION_HANDLER_CLASSES = %w(cmdb_location catalog_item departmentform catalog_category cmdb_citype cmdb_citypefield cmdb_nestedfield agent cmdb_configitem, freddy_addon)
  TRASFORMER_DIFF_CREATION_CLASSES = [STATE_FLOW_MODEL, CATALOG_ITEM_MODEL, USER_MODEL, BUSINESSRULE_MODEL, 'Workflow', HELPDESK_TAG_MODEL, 'Itil::CustomFormField', TICKET_FIELD_MODEL, SHARED_PL_MODEL, HELPDESK_PL_MODEL, CMDB_CONFIG_ITEM_MODEL]
  IGNORE_CONFLICT_MODEL_CLASSES = [STATE_FLOW_SYMBOL]

  DECIMAL_TRANSFORMER_CLASSES = [ITIL_PRODUCT_VENDOR_MODEL, CMDB_CONFIG_ITEM_MODEL, CMDB_CI_LEVEL0_FIELD_MODEL, CMDB_CI_LEVEL1_FIELD_MODEL, CMDB_CI_LEVEL2_FIELD_MODEL, CMDB_CI_LEVEL3_FIELD_MODEL, CMDB_CI_LEVEL4_FIELD_MODEL].freeze

  CMDB_DECIMAL_FIELDS = (1..10).map { |i| "decimal_ci_#{'%02d' % i}" }
  MODEL_DECIMAL_FIELDS = {
    ITIL_PRODUCT_VENDOR_MODEL => %w(price),
    CMDB_CONFIG_ITEM_MODEL => %w(salvage),
    CMDB_CI_LEVEL0_FIELD_MODEL => CMDB_DECIMAL_FIELDS,
    CMDB_CI_LEVEL1_FIELD_MODEL => CMDB_DECIMAL_FIELDS,
    CMDB_CI_LEVEL2_FIELD_MODEL => CMDB_DECIMAL_FIELDS,
    CMDB_CI_LEVEL3_FIELD_MODEL => CMDB_DECIMAL_FIELDS,
    CMDB_CI_LEVEL4_FIELD_MODEL => CMDB_DECIMAL_FIELDS
  }.deep_freeze

  CMDB_FIELD_DATE_COLUMN = (1..10).map { |i| "datetime_ci_#{'%02d' % i}" }
  CMDB_CONFIG_DATE_COLUMN = %w(assigned_on end_of_life)

  OPERATION_DELETED = :deleted
  OPERATION_ADDED = :added
  OPERATION_MODIFIED = :modified
  OPERATION_CONFLICT = :conflict
  OPERATION_SYNC_ERROR = :sync_error
  OPERATION_RESOLVED_SYNC_ERROR = :resolved_sync_error
  OPERATION_ORDER = [OPERATION_DELETED, OPERATION_MODIFIED, OPERATION_ADDED]
  MAPPER_OPERATION = %w(added modified deleted)

  DECORATOR_FORMSERV_FIELDS_FILTER_COLUMNS = {
    CATALOG_ITEM_SYMBOL => %i(hint nodegroup_skip position account_id form_id),
    DEPARTMENT_FORM_SYMBOL => %i(field_options position account_id form_id),
    SERVICE_FORM_SYMBOL => %i(position account_id form_id editable)
  }

  DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS = %i(id account_id dependent_ids position)
  DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS_WITH_CMP = %i(account_id dependent_ids position)
  VALID_FIELD_OPTIONS = %i(visible_in_portal date_only content_name required_for_closure required_for_create)
  TASK_FORM_FIELD_OPTIONS = %i(required_for_create required_for_closure)
  VALID_CHOICE_OPTIONS = %i(ola_timer deleted)

  FIELD_MODELS = [TICKET_FIELD_MODEL, ITIL_FIELD_MODEL, TICKET_NESTED_MODEL, ITIL_NESTED_MODEL, SHARED_PL_MODEL,
                  FLEXI_FIELD_MODEL, FLEXI_FIELD_DEF_MODEL, ITIL_FILED_WS_MAPPING, TICKET_FIELD_WS_MAPPING, TICKET_PICKLIST_WS_MAPPING, ITIL_PICKLIST_WS_MAPPING]
  SKIP_FIELD_MODELS = [ITIL_FILED_WS_MAPPING, TICKET_FIELD_WS_MAPPING, TICKET_PICKLIST_WS_MAPPING, ITIL_PICKLIST_WS_MAPPING]

  WORKFLOW_MODELS = [WORKFLOW_EVENT_MODEL, WORKFLOW_NODE_MODEL, WORKFLOW_MODEL]

  CREATION_TRANSFORMER_MODELS = [CONTACT_FIELD_MODEL, WORKFLOW_NODE_MODEL, CMDB_CI_TYPE_MODEL, CATALOG_ITEM_FIELD_MODEL, CATALOG_NESTED_FIELDS_MODEL, SLA_POLICY_MODEL, OLA_POLICY_MODEL, ITIL_CREDENTIAL_MODEL, CMDB_CONFIG_ITEM_MODEL].concat(FIELD_MODELS).concat(JSON_MODEL_LIST.keys)

  POSITION_COLUMN_MODELS = [TICKET_FIELD_MODEL, ITIL_FIELD_MODEL, CONTACT_FIELD_MODEL, CONTACT_FIELD_CHOICE_MODEL, CATALOG_CATEGORY_MODEL,
                            TICKET_STATUS_MODEL, ITIL_STATUS_MODEL, HELPDESK_PL_MODEL, ITIL_PL_MODEL, TICKET_SOURCE_MODEL, CMDB_CI_TYPE_FIELD_MODEL,
                            CMDB_CI_TYPE_FIELD_VALUES_MODEL, CMDB_PL_MODEL, BUSINESSCALENDAR_MODEL, SLA_POLICY_MODEL, OLA_POLICY_MODEL, ITIL_FILED_WS_MAPPING,
                            TICKET_FIELD_WS_MAPPING]

  NON_DELETE_MODULES = %w(user agent group cmdb/location itil/department catalog/item catalog/category itil/requester_group cmdb/ci_type cmdb/ci_type_field cmdb/nested_field itil/product itil/vendor itil/product_vendor itil/domain helpdesk/tag)

  REORDER_MODULES = %w(Helpdesk::TicketField Cmdb::Location)

  DIFF_TRANSFORMER_MODELS = [FIELD_HANDLER_CLASS, STATEFLOW_HANDLER_CLASS, CI_TYPE_HANDLER_CLASS, BUSINESSRULE_MODEL, "Workflow", BUSINESSCALENDAR_MODEL, BUSINESS_CALENDAR_POLICY_MODEL, SLA_POLICY_HANDLER_CLASS, OLA_POLICY_HANDLER_CLASS, CONFIG_ITEM_HANDLER_CLASS, ASSIGNMENT_POLICY_MODEL]
  CATALOG_FIELD_TRANSFORM_MODELS = [CATALOG_ITEM_MODEL, CATALOG_ITEM_FIELD_MODEL, CATALOG_NESTED_FIELDS_MODEL]

  GLOBAL_DEPENDENCY = 'dummy_global_dependency_pk'

  # added below to sync data with analytics during sb creation
  SB_ANALYTICS_SYNC_MODELS = %w(ticket_status ticket_source).freeze

  SB_ANALYTICS_FIELD_MODELS = SB_ANALYTICS_SYNC_MODELS + %w(ticket_field nested_ticket_field problem_field change_field release_field itil_nested_field status ci_type_field nested_field).freeze

  NON_DELETE_DEPENDENCIES = {
    "user" => {
        "user_email" => :user_id,
        "contact_field_data" => :user_id
    },
    "agent" => {
        "user_email" => :user_id,
        "user_role" => :user_id,
        "contact_field_data" => :user_id,
        "agent_group" => :user_id,
        "user" => :id
    },
    "group" => {
        "agent_group" => :group_id
    },
    "itil/department" => {
        "itil/department_user" => :department_id,
        "department_form_field_data" => :department_id
    },
    "catalog/item" => {
      "catalog/item_field" => :item_id,
      "catalog/item_picklist_value" => :pickable_id,
      "catalog/additional_item" => :item_id,
      "itil/attachment" => :attachable_id
    },
    'cmdb/ci_type_field' => {
      'cmdb/ci_type_field_value' => :ci_type_field_id,
      'cmdb/nested_field' => :ci_type_field_id,
      'cmdb/picklist_value' => :pickable_id
    }
  }

  NON_DELETE_DEPENDENCIES_NEST = {
    "catalog/item_picklist_value" => {
      "catalog/item_picklist_value" => :pickable_id
    },
    "catalog/item_field" => {
      "catalog/nested_field" => :item_field_id,
      "catalog/item_picklist_value" => :pickable_id
    },
    'cmdb/picklist_value' => {
      'cmdb/picklist_value' => :pickable_id
    }
  }

  DELETABLE_DEPENDENCIES_LIST = {
    "itil/custom_form_field" => {
        "itil/nested_field" => :custom_form_field_id,
        "itil/picklist_value" => :pickable_id
    },
    "helpdesk/ticket_field" => {
        "helpdesk/nested_ticket_field" => :custom_form_field_id,
        "helpdesk/picklist_value" => :pickable_id
    }
  }
  DELETE_DEPENDENT_MODIFICATION = {
    "agent" => { "user" => [:helpdesk_agent, :privileges, :privileges_adv] }
  }
  WORKFLOW_COLUMN_MOD_MAP = {
      responder_id: :User,
      owner_id: :User,
      group_id: :Group,
      send_approval_mail: :User,
      send_email_to: :User,
      email: :User,
      from_email: :User,
      to_emails: :User,
      wf_reporting_manager: :User,
      wf_department_head: :User,
      reporting_manager_id: :User,
      send_email_to_agent: :User,
      send_email_to_group: :Group,
      location: :"Cmdb::Location",
      requested_catalog_categories: :"Catalog::Category",
      requested_catalog_items: :"Catalog::Item",
      source: :"Helpdesk::TicketSource",
      agent_id: :User,
      user_id: :User,
      department_id: :"Itil::Department",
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
      share_ticket_with: :User,
      associated_asset_ids: :"Cmdb::ConfigItem"
  }

  BUSINESSRULE_REQ_GROUP_MAP = {
    group_id: :'Itil::RequesterGroup',
    group_ids: :'Itil::RequesterGroup'
  }

  BUSINESSRULE_COLUMN_MOD_MAP = {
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
    requested_catalog_items: :"Catalog::Item",
    source: :"Helpdesk::TicketSource",
    status: :"Helpdesk::TicketStatus",
    role_ids: :Role
 }

  WORKFLOW_STATUS_MAP = {
      ticket: :"Helpdesk::TicketStatus",
      problem: :problem_status,
      change: :change_status,
      release: :release_status,
      configitem: :"Cmdb::CiTypeFieldValues"
  }

  CREATE_STATE = {
      data_to_file: 20,
      account_create: 30,
      file_to_data: 50,
      post_migration: 10
  }

  DIFF_STATE = {
    data_to_file: 30,
    data_to_file_sandbox: 30,  # To be removed after v2 sandbox adoption
    data_to_file_prod: 30,  # To be removed after v2 sandbox adoption
    merge_branch: 40
  }

  SYNC_STATE = {
      get_diff: 20,
      validate_sync: 20,
      construct_txn_hash: 10,
      sync: 50
  }

  DECORATOR_REMOVAL_MAP = {
     TICKET_FIELD_MODEL => [:position, :prefered_ff_col],
     ITIL_FIELD_MODEL => [:position, :column_name],
     TICKET_NESTED_MODEL => [:prefered_ff_col],
     ITIL_NESTED_MODEL => [:column_name],
     CMDB_NESTED_FIELD_MODEL => [:column_name],
     CONTACT_FIELD_MODEL => [:position],
     CONTACT_FIELD_CHOICE_MODEL => [:position],
     TICKET_STATUS_MODEL => [:position],
     TICKET_SOURCE_MODEL => [:position],
     ITIL_STATUS_MODEL => [:position],
     HELPDESK_PL_MODEL => [:position, :display_id],
     ITIL_PL_MODEL => [:position, :display_id],
     USER_MODEL => [:privileges, :privileges_adv],
     AGENT_MODEL => [:scopes],
     CATALOG_CATEGORY_MODEL => [:position, :group_visibility, :ancestory, :ancestory_depth, :visibility, :agent_group_visibility],
     CATALOG_ITEM_MODEL => [:quantity, :package],
     CMDB_CI_TYPE_FIELD_MODEL => [:position, :field_options, :column_name],
     CMDB_CI_TYPE_FIELD_VALUES_MODEL => [:position],
     CMDB_PL_MODEL => [:position],
     ITIL_PRODUCT_MODEL => [:description_html],
     AGENT_GROUP_MODEL => [:privileges],
     HELPDESK_TAG_MODEL => [:tag_uses_count],
     GROUP_MODEL => [:ocs_schedule_id],
     ITIL_FILED_WS_MAPPING => [:position],
     TICKET_FIELD_WS_MAPPING => [:position]
  }

  FEATURES_TO_SKIP = %w[MlTfsFeature AlertManagementFeature DisplayAlertIntelligenceFeature WorkloadManagementFeature]

  ASSOCIATIONS_UPDATE_INDEX_LIST = [
    USER_MODEL,
    ITIL_DEPARTMENT_MODEL,
    "UserEmail",
    WORKFLOW_MODEL,
    CATALOG_ITEM_MODEL,
    ITIL_VENDOR_MODEL,
    ITIL_PRODUCT_MODEL,
    CMDB_CONFIG_ITEM_MODEL
  ]
  # Diff hash needs to have id key with .txt extension. .e.g.:{"helpdesk/ticket_field": {"modified": {"21369.txt": {"field_options": [null,"Dummy tezt"]}}}}
  PLANNING_FIELDS_MAPPER = {change_reason: {name: "-1.txt", label: 'itil.change.types.change_reason'},
                            change_impact: {name: "-2.txt", label: 'itil.change.types.change_impact'},
                            change_plan:   {name: "-3.txt", label: 'itil.change.types.change_plan'},
                            backout_plan:  {name: "-4.txt", label: 'itil.change.types.backout_plan'}}

  # temp features that without data dependancy can be directly added. Otherwise, should be explicitly taken care.

  FLAG_CONFIGS = [
    :catalog_extra_fields, :change_fields_rename, :api_requested_for_lookup,
    :diff_without_lcs,
    :non_flexi_tf_special_limit, :login_with_alias,
    :sandbox_v2, :sandbox_v3, :esm_sandbox,
    :api_v1_restricted, :api_v1_deprecated_wf_feature, :api_v1_deprecated_pc_feature,
    :catalog_item_icon_sb, :sandbox_assets,
    :ticket_custom_lookup, :try_portal_designer_erm, :deprecate_api_v1, :basic_auth_api_v2_deprecation, :freshid_post_logout_redirect,
    :ticket_archival, :wf_seamless_exe, :ticket_activity_reporting, :emb_lnb_customisation, :emb_modern_text_editor,
    :ms_teams_v2, :block_agent_deprecated_attrs, :service_request_description, :freddy_config, :freddy_insights, :solution_article_generator,
    :response_suggester, :ticket_summary, :ticket_resolution_summary, :restricted_groups_in_secondary_workspaces, :itsm_add_cc_share_wf,
    :zoom_integration, :co_lookup_field_type,
    :native_discovery_cloud_recon_v2, :custom_mailbox_enhancements, :itam_advanced,
    :advanced_cloud_hierarchy_migration, :itam_hybrid_discovery, :itam_cloud_compute_old, :approvals_writes_to_service, :itsm_approval_reversesync,
    :itam_deprecated_cloud_actions, :parallel_approvals, :itam_asset_custom_lookup, :er_server_side_session_mgmt]

  # flags that have to be launched as part of sandbox account creation

  PL_DISPLAY_ID_MAPPER = { TICKET_FIELD_MODEL => :helpdesk_picklistvalue_display_id,
                           HELPDESK_PL_MODEL => :helpdesk_picklistvalue_display_id,
                           ITIL_FIELD_MODEL => :itil_picklistvalue_display_id,
                           ITIL_PL_MODEL => :itil_picklistvalue_display_id,
                           SHARED_PL_MODEL => :itil_sharedpicklistvalue_display_id,
                           CONTACT_FIELD_CHOICE_MODEL => :contactfieldchoice_display_id }

  COPYABLE_USER_MODULES = %w(reporting_manager_id wf_reporting_manager wf_department_head user_id)
  USER_COPY_META = %w(send_approval_mail send_email_to user_id all_users requesters reporting_manager_id wf_reporting_manager wf_department_head requester_id custom_lookup custom_multi_lookup)
  USER_LOOKUP_SOURCES = %w(all_users requesters)
  PL_DISPLAY_ID_MODS = %w(Helpdesk::PicklistValue Itil::PicklistValue Itil::SharedPicklistValue ContactFieldChoice)

  CONDITION_NODE_LIST = COPYABLE_USER_MODULES | USER_LOOKUP_SOURCES | %w(wf_requester_groups tag_names custom_multi_lookup custom_lookup associated_asset_ids impacted_service_ids)
  ACTION_NODE_LIST = %w(send_approval_mail set_requester set_request_for add_a_cc user_id send_email_to remove_tag custom_lookup custom_multi_lookup)
  EVENT_NODE_REGEX = %w(custom_multi_lookup custom_lookup)
  BO_RECORDS_CONFLICT_IGNORE = [:bo_updated_at, :bo_updated_by]
  BO_FIELDS_CONFLICT_IGNORE = [:bo_created_by, :bo_updated_at, :bo_created_at, :bo_updated_by, :bo_display_id]
  BO_DIFF_DATA_KEYS = [:ancestor_data, :sandbox_data, :prod_data]
  STANDARD_CUSTOM_OBJECT = %w(asset_fields)
  STANDARD_ITAM_CUSTOM_OBJECTS = %w(inventory_asset_fields inventory_resource_fields inventory_device_fields)
  WF_CHANGE_APPROVAL_LIST = %w(cab_data user_data cab_agents reader_data)

  CIRCULAR_DEPENDENCY = {
    'Group' => {
      business_calendar_id: 'BusinessCalendar'
    }
  }

  WS_MAPPING_MODELS = [ITIL_FILED_WS_MAPPING, TICKET_FIELD_WS_MAPPING, TICKET_PICKLIST_WS_MAPPING, ITIL_PICKLIST_WS_MAPPING]

  CONFLICT_MAPPER_CHILD_MODULES = %w(helpdesk/picklist_value helpdesk/nested_ticket_field helpdesk/ticket_field helpdesk/field_choice_ws_mapping helpdesk/ticket_status helpdesk/ticket_source contact_field_choice)

  DIRTY_DATA_PERSISTED_MODULES = [
    "ContactField",
    "ContactFieldChoice",
    TICKET_FIELD_MODEL,
    "Helpdesk::NestedTicketField",
    "Helpdesk::TicketStatus",
    "Helpdesk::PicklistValue",
    "FlexifieldDefEntry",
    "Helpdesk::Section",
    "Helpdesk::SectionField",
    "Helpdesk::SectionPicklistValueMapping",
    "Itil::CustomFormField",
    "Itil::NestedField",
    "Itil::Status",
    "Itil::PicklistValue",
    'Helpdesk::TicketSource',
    'Cmdb::CiTypeField',
    'Cmdb::CiTypeFieldValues'
  ]

  DIRTY_DATA_IGNORABLE_COLUMNS = {
    TICKET_FIELD_MODEL => %w(name),
    'Catalog::NestedField' => %w(name)
  }

  MODULES_NAME_MAPPER = {
    'Itil::ProblemField' => 'itil/custom_form_field',
    'Itil::ChangeField' => 'itil/custom_form_field',
    'Itil::ReleaseField' => 'itil/custom_form_field',
    'Itil::ChangeAnalysisField' => 'itil/custom_form_field',
    'Itil::Cab' => 'group',
    'Itil::ItTaskForm' => 'service_form'
  }

  # We need this since at model level parent_module is defined for non sandbox purpose
  OVERRIDE_PARENT_MODULES_LIST = %w(Itil::ItTaskForm)

  ROLE_SPECIFIC_MODULES = %w(Role User UserEmail UserRole Agent WorkspacePrivilege)

  PRODUCTION_BRANCH = 'production'
  SANDBOX_BRANCH = 'sandbox'

  IGNORE_SB_MAPPER_FILTER = %w(Config)

  IGNORE_SB_MAPPER_FILTER_CHILD_MOD = %w(Catalog::ItemField
    Catalog::AdditionalItem
    Catalog::NestedField
    Helpdesk::PicklistValue
    Itil::PicklistValue,
    Cmdb::CiLevel_0Field
    Cmdb::CiLevel_1Field
    Cmdb::CiLevel_2Field
    Cmdb::CiLevel_3Field
    Cmdb::CiLevel_4Field
  )

  CATEGORY_SHAREABLE_MODELS = [
    TICKET_FIELD_MODEL,
    ITIL_PROBLEM_MODEL,
    ITIL_CHANGE_MODEL,
    ITIL_RELEASE_MODEL
  ]

  TPCR_FIELD_MODELS = [
    TICKET_FIELD_MODEL,
    ITIL_PROBLEM_MODEL,
    ITIL_CHANGE_MODEL,
    ITIL_RELEASE_MODEL,
    ITIL_CHANGE_PLANNING
  ]

  MOD_VS_FIELD_ASSOC = {
    ticket: 'all_ticket_fields',
    problem: 'problem_fields',
    change: 'change_fields',
    release: 'release_fields',
    asset: 'ci_type_fields'
  }

  CMDB_FIELD_DATA_MODEL_MAPPING = {
    'Cmdb::CiLevel0Field' => 'Cmdb::CiLevel_0Field',
    'Cmdb::CiLevel1Field' => 'Cmdb::CiLevel_1Field',
    'Cmdb::CiLevel2Field' => 'Cmdb::CiLevel_2Field',
    'Cmdb::CiLevel3Field' => 'Cmdb::CiLevel_3Field',
    'Cmdb::CiLevel4Field' => 'Cmdb::CiLevel_4Field'
  }

  CMDB_LEVEL_FIELDS_MODULES = CMDB_FIELD_DATA_MODEL_MAPPING.values.map { |klass| klass.underscore.to_sym }
end
