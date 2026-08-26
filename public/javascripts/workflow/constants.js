var WORKFLOW_CONSTANTS = {
    DEPENDENT_FIELD_TYPE: ['dependent_dd', 'category_dep_dd'],
    DEPENDENT_KEYS: ['3', '4'],
    FIELDS_TYPE: {
        'dependent_dd': '3',
        'category_dep_dd': '4'
    },
    // action edit data
    SERVICE_ITEM_LOOKUP_OPTS: [
        'send_approval_mail', 
        'add_watcher', 
        'responder_id', 
        'set_requester', 
        'set_request_for',
        'add_a_cc'
    ],

    PREFIX_ID_NODE_MAP: {
        'READER': 'R',
        'ORCHESTRATION': 'A',
        'PARSER': 'P',
        'WEBREQUEST': 'W',
        'EXPRESSION': 'E',
        'TIMER': 'T',
        'SUBFLOW': 'S',
        'LOOP_BLOCK': 'L'
    },
    // mutable value to set next wf_node_id in grid.
    NODE_RANGE: {
        'EVENT': 0,
        'SCHEDULE': 0,
        'CONDITION': 20000,
        'ACTION': 40000,
        'PARSER': 50000,
        'READER': 60000,
        'ORCHESTRATION': 70000,
        'WEBREQUEST': 55000,
        'EXPRESSION': 65000,
        'TIMER': 80000,
        'INPUT': 11000,
        'SUBFLOW': 90000,
        'LOOP_BLOCK': 85000,
        'FOR_LOOP': 11001,
        'DO_WHILE_LOOP': 11002
    },
    // immutable value used for prefix id
    PREFIX_ID_RANGE: {
        'PARSER': 50000,
        'READER': 60000,
        'ORCHESTRATION': 70000,
        'WEBREQUEST': 55000,
        'EXPRESSION': 65000,
        'TIMER': 80000,
        'SUBFLOW': 90000,
        'LOOP_BLOCK': 85000
    },
    // Immutable value to find the node_type
    NODE_RANGE_MAP: {
        'parser': [50000, 55000],
        'webrequest': [55000, 60000],
        'reader': [60000, 65000],
        'expression': [65000, 70000],
        'orchestration': [70000, 75000],
        'timer': [80000, 85000],
        'input': [11000, 15000],
        'subflow': [90000, 95000],
        'loop_block': [85000, 90000]
    },
    // nodes which contains Prefix ids- P1/R1/A1/W1
    PREFIX_ID_NODES: ['READER', 'ORCHESTRATION', 'PARSER', 'WEBREQUEST', 'EXPRESSION', 'TIMER', 'SUBFLOW', 'LOOP_BLOCK'],
    // node that doesn't use workflow filters
    CUSTOM_FILTER_MODAL: ['reader', 'parser', 'webrequest', 'expression', 'timer'],
    // nodes doesn't have branching(yes/no, approved/rejected)
    SINGLE_TARGET_NODES: ['EVENT', 'READER', 'ORCHESTRATION', 'PARSER', 'WEBREQUEST', 'EXPRESSION', 'SCHEDULE', 'TIMER', 'INPUT', 'SUBFLOW', 'LOOP_BLOCK', 'FOR_LOOP', 'DO_WHILE_LOOP'],
    // condition next target nodes
    COND_TARGET_NODES: ['ACTION', 'CONDITION', 'READER', 'ORCHESTRATION', 'PARSER', 'WEBREQUEST', 'EXPRESSION', 'TIMER', 'SUBFLOW', 'LOOP_BLOCK'],
    // condition next target nodes show add link.
    COND_BRANCHING_TRAGETS: ['ACTION', 'READER', 'ORCHESTRATION', 'PARSER', 'WEBREQUEST', 'EXPRESSION', 'TIMER', 'SUBFLOW', 'LOOP_BLOCK'],
    // support dynamic placeholder-list addition for custom filter modals(orc, parser).
    ORC_PARSER_PLACEHOLDER: ['orchestration', 'parser'],
    DYNAMIC_PLACEHOLDER:['orchestration', 'parser', 'reader', 'webrequest', 'expression', 'output', 'subflow'],
    // common function constructing node data -  postData
    CREATE_NODE_DATA: ['condition', 'reader', 'parser', 'expression'],
    // store names for reader, orch, parser nodes
    STORE_TYPES: { 
        'reader': 'current_readers', 
        'orchestration': 'current_orchs', 
        'parser': 'current_parser', 
        'webrequest': 'current_webrequest',
        'expression': 'current_expression',
        'input': 'current_input',
        'subflow': 'current_subflow',
        'loop_block': 'current_loop'
    },
    // orch, parser data to show in reader filters
    READER_TYPES: { 
        'orchestration': 'orch_reader_options',
        'reader': 'reader_reader_options',
        'parser': 'parser_reader_options', 
        'webrequest': 'webrequest_reader_options',
        'expression': 'expression_reader_options',
        'subflow': 'subflow_reader_options',
        'input': 'subflow_reader_options',
        'loop_block': 'loop_reader_options'
    },
    // orch, parser data to show in placeholders
    PLACEHOLDER_TYPES: { 
        'orchestration': 'orchestration_placeholder', 
        'parser': 'parser_placeholder', 
        'webrequest': 'webrequest_placeholder',
        'expression': 'expression_placeholder',
        'input': 'input_placeholder',
        'subflow': 'subflow_placeholder',
        'loop_block': 'loop_placeholder'
    },

    // Show Link Error while inserting a node between E->E
    EVENT_LINK_ERROR: ['CONDITION', 'READER', 'PARSER'],

    PARSER_DATA_TYPES: [
        'string',           // 0
        'object',           // 1
        'arrayofobjects',   // 2
        'arrayofstrings',   // 3
        'arrayofnumbers',   // 4
        'number',           // 5
        'boolean',          // 6
        'arrayofbooleans'   // 7
    ],

    PARSER_COLLECTION_TYPES: ['object', 'arrayofobjects', 'arrayofstrings', 'arrayofnumbers', 'arrayofbooleans'],

    // Added to concat associated list to the selected module to render in Action Node
    ACTION_ASSOCIATIONS: { 
        'ticket': 'associated_child_tickets', 
        'change': 'associated_problems', 
        'problem': 'associated_tickets', 
        'release': 'associated_changes',
        'alert': 'create_incident' 
    },
    
    TEMPLATE_PATH_LIST: {
        elements: 'workflow/templates/forms/elements',
        slack: 'workflow/templates/forms/slack',
        note: 'workflow/templates/forms/note',
        description: 'workflow/templates/forms/description',
        fr_project: 'workflow/templates/forms/fr_project',
        fr_task: 'workflow/templates/forms/fr_task',
        task: 'workflow/templates/forms/task',
        webhook: 'workflow/templates/forms/webhook',
        email: 'workflow/templates/forms/email',
        email_select: 'workflow/templates/forms/email',
        edit_populate: 'workflow/templates/edit_populate',
        dropdown_options: 'workflow/templates/rule-dropdown-option',
        rule: 'workflow/templates/rule',
        dropdown: 'workflow/templates/rule-dropdown',
        group_dropdown: 'workflow/templates/rule-group-dropdown',
        placeholder_accordion: 'workflow/templates/placeholder-accordion',
        rule_container: 'workflow/templates/rule-container',
        reader: 'workflow/templates/edit_templates/reader',
        modal: 'workflow/templates/modal',
        service_items_issues_modal: 'workflow/templates/service_items_issues_modal',
        doc_gen_error_service_item: 'workflow/templates/doc_gen_error_service_item',
        doc_gen_error_view_details: 'workflow/templates/doc_gen_error_view_details',
        doc_gen_dropdown_label: 'workflow/templates/doc_gen_dropdown_label',
        custom_fields: 'workflow/templates/forms/sr_custom_fields',
        custom_action_app_payload: 'workflow/templates/forms/custom_action_app_payload',
        orch_app_payload: 'workflow/templates/forms/orchestration',
        parser: 'workflow/templates/edit_templates/parser',
        webrequest: 'workflow/templates/edit_templates/webrequest',
        new_webhook: 'workflow/templates/forms/new_webhook',
        expression: 'workflow/templates/edit_templates/expression',
        schedule: 'workflow/templates/edit_templates/schedule_event',
        timer: 'workflow/templates/edit_templates/timer',
        approval_mail_group: 'workflow/templates/forms/approval-mail-group/wrapper',
        dropdown_option_with_msp_client: 'workflow/templates/dropdown_option_with_msp_client_info'
    },

    TEMPLATE_FORMS: ["task", "webhook", "email_select", "email", "slack", "note", 'fr_project', 'fr_task', 'approval_mail_group', 'description'],

    // For deleting keys that are not stored in DB data
    WEBREQUEST_KEYS_DELETION: ['auth_type', 'auth_key', 'auth_value', 'webhook_header_key', 'webhook_header_val'],
    // For  removing webhook value in keys if credential is present
    WEBHOOK_KEYS_DELETION: ['username', 'password', 'api_key'],
    // request types for Trigger webhook/Webrequest node
    REQUEST_TYPES: [
        { name: '1', value: 'GET'},
        { name: '2', value: 'POST'},
        { name: '3', value: 'PUT'},
        { name: '4', value: 'PATCH'},
        { name: '5', value: 'DELETE'}
    ],
    // authentication types for webrequest node
    AUTH_TYPES: [
        {name: '1', value: I18n.t('js_translations.wf_webrequest.auth_types.api_key')},
        {name: '2', value: I18n.t('js_translations.wf_webrequest.auth_types.basic_auth')},
        {name: '3', value: I18n.t('js_translations.wf_webrequest.auth_types.no_auth')}
    ],
    
    AUTH_KEYS: {
        '1': ['api_key', 'api_value'],
        '2': ['username', 'password']
    },
    // nodes that have hidden event
    HIDDEN_NODES: ['approval', 'orchestration', 'webrequest', 'timer'],
    // webrequest response context
    WEB_REQUEST_OUTPUT: ['status_code', 'response_body', 'response_headers'],
    // nodes that can be leaf nodes
    LEAF_NODES: ['ACTION', 'ORCHESTRATION', 'WEBREQUEST', 'SUBFLOW', 'LOOP_BLOCK'],
    // Used for hidden node operations
    ORCH_WEB_NODES: ['orchestration', 'webrequest', 'timer'],
    // Lookup field types
    LOOKUP_FIELD_TYPES: ['custom_lookup', 'custom_multi_lookup'],
    // Expression Result context
    EXPR_OUTPUT: ['result'],
    // Expression node output return types
    EXPR_OUTPUT_TYPES: {'1': 'string', '2': 'number', '3': 'boolean', '4': 'date', '5': 'date_time', '6': 'decimal' },
    // Condition expression return type
    EXPR_COND_RETURN_TYPE: '3',

    // //Scheduled Event Node data
    
    //type of schedule
    SCHEDULE_TYPES: [
        { name: '10001', value: I18n.t('js_translations.schedule_node.type.daily'),  default_name: 'daily'},
        { name: '10002', value: I18n.t('js_translations.schedule_node.type.weekly'), default_name: 'weekly'},
        { name: '10003', value: I18n.t('js_translations.schedule_node.type.monthly'), default_name: 'monthly'},
        { name: '10004', value: I18n.t('js_translations.schedule_node.type.once'), default_name: 'once'}
    ],

    SCHEDULE_TYPE_HASH: {},

    // Days of the month
    DAYS_OF_MONTH: ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10',
                    '11', '12', '13', '14', '15', '16', '17', '18', '19', '20',
                    '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31'],

    TIME_LIST: {
        '24h': new WFTIMEService().generateTimeSeriesInRange(0, 1440, 15,  true),
        '12h': new WFTIMEService().generateTimeSeriesInRange(0, 1440, 15,  false)
    },

    MOMENT_DATE_FORMAT: {
        'd M, yy': 'D MMM, YYYY',
        'M d, yy': 'MMM D, YYYY',
        'yy, M d': 'YYYY, MMM D'
    },

    // expression sample values
    EXPR_SAMPLE_VALUES: {'String': '‘Freshservice’', 'Numeric': 1234, 'Boolean': 'True/False', 'ISO Date (yyyy-mm-dd)': '‘2022-01-02’', 'ISO DateTime (yyyy-mm-ddThh:mm:ssZ)': '‘2022-01-02T12:24:30Z’'},
    // Function type for expression node
    EXPR_FUNC_TYPES: {1: I18n.t('js_translations.workflow_expression.arithmetic'), 2: I18n.t('js_translations.workflow_expression.logical'), 3: I18n.t('js_translations.workflow_expression.string'), 4: I18n.t('js_translations.workflow_expression.maths'), 5: I18n.t('js_translations.workflow_expression.date'), 6: I18n.t('js_translations.workflow_expression.if') },

    TIMERNODE: {
        'pause_for': [{name: '1', value: I18n.t('js_translations.timer_node.seconds')}, {name: '2', value: I18n.t('js_translations.timer_node.minutes')}, {name: '3', value: I18n.t('js_translations.timer_node.hours')}, {name: '4', value: I18n.t('js_translations.timer_node.days')}],
        'based_on': {calendar_hours: '1', business_hours: '2'},
        'based_on_list': [{name: '1', value: I18n.t('js_translations.timer_node.calendar_hours')}, {name: '2', value: I18n.t('js_translations.timer_node.business_hours')}],
        'based_on_type': {auto_bh: '1', manual_bh: '2'},
        'branch_limit': 5
    },
    // Owner of Impacted Services Constant
    OWNER_OF_IMPACTED_SERVICES: '-10',

    EMPTY_CONDITION_OPTIONS: ['is_empty', 'is_not_empty', 'is_included', 'is_not_included', 'done', 'not_done', 'valid_url', 'not_valid_url'],

    FILTER_RULE_NOTES: {
        disable_asset_discovery: I18n.t('js_translations.asset_discovery.workflow_disable_note')
    },

    READER_RECORD: {
        'id': 'bo_records',
        'name': 'bo_records',
        'value': I18n.t('js_translations.reader_records'),
        'visible': true,
        'field_type': 'custom_number',
        'domtype': 'number',
        'operatortype': 'reader',
        'placeholder_name': 'bo_records',
        'placeholder_value': I18n.t('js_translations.reader_records'),
        'reader_operatortype': 'association',
        'bo_id': null,
        'is_enhanced_reader_field': true
    },

    // ESM constants
    GLOBAL_WORKSPACE_ID: 1,
    
    MAX_RESPONDER_GROUPS: 5,

    AUTOCOMPLETE_URL_MAP: {
        integration_id: '/api/_/alert-management/integrations',
        service_id: '/api/_/services',
        d24AutoComplete: '/api/_/itam/${TYPE}/autocomplete/?advanced=',
        user_id: '/api/_/requesters/',
        department_id: '/api/_/departments/',
    },

    //take action constants
    ORCH_CONFIG_MAP :{1: 'saved', 2: 'dynamic'},
    ORCH_CONFIG_TYPES : [
        { id: 1, name: 'saved', value: I18n.t('js_translations.workflow_apps.saved_config'), desc: I18n.t('js_translations.workflow_apps.saved_config_info') }, 
        { id: 2, name: 'dynamic', value: I18n.t('js_translations.workflow_apps.dynamic_config'), desc: I18n.t('js_translations.workflow_apps.dynamic_config_info') }
      ],
    MODULES_WITH_AGGREGATE_CONDS: ['work_item' ,'pull_request'],
    AGGREGATE_CONDITIONS: {
        SPECIFIC_ITEMS: 4
    },
    UNSUPPORTED_OPTIONS_SUB_CONDITION: {
        pull_request: ['ci_check_status']
    },
    SSH_APP_NAME: 'ssh_-_orch',
    CREDENTIAL_FIELDS: ['pem_key'],
    INLINE_ORCH_APPS: ['powershell_-_orch','ssh_-_orch'],

    // DOC GEN
    AUTOCOMPLETE_FIELDS: ['tag_names', 'alert_tags', 'integration_id', 'service_id', 'dept_ids', 'associated_asset_ids', 'impacted_service_ids', 'contract', 'software_name', 'remove_tag'],
    DROPDOWN_AUTOCOMPLETE_FIELDS: ['department_id_value', 'department_name', 'department_id', 'department_names', 'user_id', 'tag_names', 'dept_ids', 'associated_asset_ids', 'impacted_service_ids', 'alert_tags', 'contract', 'software_name', 'remove_tag', 'wf_requester_groups', 'location', 'client_display_id'],
    MSP: {
        CLIENT_INFO_APPLICABLE_FIELDS:  ['set_requester', 'set_request_for', 'share_ticket_with', 'wf_reporting_manager', 'reporting_manager_id', 'from_email', 'to_emails', 'email', 'department_name', 'department_id', 'dept_ids', 'wf_requester_groups', 'location', 'locations', 'departments', 'requesters', 'all_users', 'agents', 'department_id_value', 'add_a_cc'],
        BELONGS_TO_WORKSPACE_FIELDS: ['set_requester', 'set_request_for', 'share_ticket_with', 'wf_reporting_manager', 'reporting_manager_id', 'from_email', 'to_emails', 'email', 'add_a_cc'],
        EXCLUDE_WORKSPACES_PARAMS: ['wf_requester_groups', 'department_id_value'],
        AUTOCOMPLETE_EMAIL_FIELDS:  ['to_emails', 'from_email', 'email'],
        LOOKUP_ATTRIBUTES_WITH_BELONGS_TO_QUERY_PARAM: ["requesters", 'all_users'],
        LOOKUP_ATTRIBUTES_WITH_WORKSPACE_MAPPING: ['departments', 'locations'],
        CONTACT_AUTOCOMPLETE_FIELDS: ['wf_requester_groups', 'location'],
        CLIENT_AUTOCOMPLETE_FIELDS: ['client_display_id'],
        CLIENT_ACTIVE_FILTER_FIELDS: ['client_display_id']
    },
    ACCORDION_PILLS: {
        MAX_ITEM_SHOW_COUNT: 3,
        HIDE_ITEM_COUNT: 2,
        SHIMMER_COUNT: 4
    },
    // once per workflow event types
    NON_REPEATING_EVENTS: ['create'],// can extend to ['create', 'delete'] later
    
    WAAS_ASSET_WF_AUTOCOMPLETE_FIELDS: ['physical_subtype', 'physicalsubtype_id','test_subtype','device_alias','service_level', 'customer_name','building_name','storage_room_name','asset_type','asset_type_id','vendor_name','rack_name'],

    COLLAPSIBLE_GROUP_KEYS: {
        service_item: ['shared_field']
    }
};

WORKFLOW_CONSTANTS.SCHEDULE_TYPES.each(function(pair) {
    WORKFLOW_CONSTANTS.SCHEDULE_TYPE_HASH[pair.default_name] = pair.name;
});
