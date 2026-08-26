var SANDBOX_CONSTANTS = {

    MODULE_DETAILS_MAP: {
        "business_calendar": {
            "icon": "admin-icon-business-hours",
            "ui_text": I18n.t("js_translations.business_calendars"),
            "url": "/admin/business_calendars/{id}/edit",
            "url_esm": "/ws/{workspace_id}/admin/business_calendars/{id}/edit"
        },
        "business_calendar_policy": {
            "icon": "admin-icon-business-hours",
            "ui_text": I18n.t("js_translations.business_calendar_policies"),
            "url": "/admin/business_calendars?edit_policy={id}",
            "url_esm": "/ws/{workspace_id}/admin/business_calendars?edit_policy={id}"
        },
        "user": {
            "icon": "admin-icon-requesters",
            "ui_text": I18n.t("js_translations.user"),
            "url": "/itil/requesters/{id}/edit"
        },
        "agent": {
            "icon": "admin-icon-agent",
            "ui_text": I18n.t("js_translations.agent"),
            "url": "/agents/{id}/edit"
        },
        "role": {
            "icon": "admin-icon-role",
            "ui_text": I18n.t("js_translations.role"),
            "url": "/admin/roles/{id}/edit",
            "url_esm": "/a/admin/roles/{id}/edit"
        },
        "group": {
            "icon": "admin-icon-group",
            "ui_text": I18n.t("js_translations.group"),
            "url": "/groups/{id}/edit",
            "url_esm": "/ws/{workspace_id}/admin/agent_groups"
        },
        "helpdesk/sla_policy": {
            "icon": "admin-icon-sla",
            "ui_text": I18n.t("js_translations.sla"),
            "url": "/helpdesk/{module_name}sla_policies/{id}/edit",
            "url_esm": "/ws/{workspace_id}/admin/{module_name}sla_policies/{id}/edit"
        },
        "helpdesk/ola_policy": {
            "ui_text": I18n.t("js_translations.ola"),
            "url": "/helpdesk/ola_policies/{id}/edit",
            "url_esm": "/ws/{workspace_id}/ola_policies/{id}/edit"
        },
        "itil/department": {
            "icon": "admin-icon-departments",
            "ui_text": I18n.t("js_translations.departments"),
            "url": "/itil/departments/{id}/edit"
        },
        "cmdb/location": {
            "icon": "admin-icon-locations",
            "ui_text": I18n.t("js_translations.locations"),
            "url": "/cmdb/locations/{id}/edit"
        },
        "itil/cab": {
            "icon": "admin-icon-cab",
            "ui_text": I18n.t("js_translations.cab"),
            "url": "/itil/cabs/{id}/edit"
        },
        "contact_field": {
            "icon": "admin-icon-requester-fields",
            "ui_text": I18n.t("js_translations.contact_field"),
            "url": "/admin/user_fields"
        },
        "contact_field_choice": {
            "icon": "admin-icon-requester-fields",
            "ui_text": I18n.t("js_translations.contact_field_choices"),
            "url": "/admin/user_fields"
        },
        "helpdesk/ticket_field": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.ticket_field"),
            "url": "/itil/templates#ticket_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#ticket_fields"
        },
        "helpdesk/ticket_source": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.ticket_source_field"),
            "url": "/itil/templates#ticket_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#ticket_fields"
        },
        "itil/problem_field": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.problem_field"),
            "url": "/itil/templates#problem_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#problem_fields"
        },
        "itil/change_field": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.change_field"),
            "url": "/itil/templates/form_fields#change_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#change_fields"
        },
        "itil/change_analysis_field": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.change_planning_fields"),
            "url": "/itil/templates#change_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#change_fields"
        },
        "itil/release_field": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.release_field"),
            "url": "/itil/templates#release_fields",
            "url_esm": "/ws/{workspace_id}/admin/templates/form_fields#release_fields"
        },
        "itil/shared_picklist_value": {
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.shared_picklist_value"),
            "url": "/itil/templates",
            "url_esm": "/ws/{workspace_id}/admin/templates"
        },
        "config/config": {
            "icon": "admin-icon-closure_rules",
            "ui_text": I18n.t("js_translations.sandbox.closure_rules.title"),
            "url": "/admin/closure_rules",
            "url_esm": "/ws/{workspace_id}/admin/closure_rules"
        },
        "department_form": {
            "icon": "admin-icon-department-fields",
            "ui_text": I18n.t("js_translations.department_fields"),
            "url": "/admin/department_fields"
        },
        "service_catalog": {
            "icon": "admin-icon-service_catalog",
            "ui_text": I18n.t("js_translations.service_catalog"),
            "url": "/catalog/{form_type}/{id}/edit",
            "url_esm": "/ws/{workspace_id}/catalog/{form_type}/{id}/edit"
        },
        "state_machine/state_flow": {
            "icon": "admin-icon-change_lifecycle",
            "ui_text": I18n.t("js_translations.sandbox.change_lifecycle.name"),
            "url": "/admin/change_management/{id}",
            "url_esm": "/ws/{workspace_id}/admin/change_management/{id}"
        },
        "workflow/wf_base": {
            "icon": "admin-icon-workflow",
            "ui_text": I18n.t("js_translations.workflow_automator"),
            "url": "/admin/{module_name}_automators/{id}",
            "url_esm": "/ws/{workspace_id}/admin/{module_name}_automators/{id}"
        },
        "itil/requester_group": {
            "icon": "admin-icon-group",
            "ui_text": I18n.t("js_translations.requester_group"),
            "url" : "/ws/{workspace_id}/itil/requester_groups/{id}/edit",
            "url_esm" : "/ws/{workspace_id}/admin/requester_groups/{id}/edit"
        },
        "none": {
            "icon": "admin-icon-agent",
            "ui_text": "Unknown Module",
            "url": "#"
        },
        "itil/domain":{
          "icon": "admin-icon-domain",
          "ui_text": I18n.t("js_translations.domain"),
          "url": "#"
        },  
        "itil/vendor":{
          "icon": "admin-icon-vendors",
          "ui_text": I18n.t("js_translations.vendor"),
          "url": "/itil/vendors/{id}"
        },
        "itil/product":{
          "icon": "admin-icon-product_catalogue",
          "ui_text": I18n.t("js_translations.product"),
          "url": "/itil/products/{id}"
        },
        "cmdb/ci_type":{
          "icon": "admin-icon-asset_types",
          "ui_text": I18n.t("js_translations.ci_types"),
          "url": "/cmdb/ci_type_fields/{id}/edit"
        },
        "cmdb/finance/depreciation": {
            "icon": "admin-icon-financial_management",
            "ui_text": I18n.t("js_translations.ci_finance_depreciation"),
            "url": "/cmdb/finance",
        },
        "cmdb/config_item": {
            "icon": "admin-icon-assets",
            "ui_text": I18n.t("js_translations.config_items"),
            "url": "/cmdb/items/{id}",
        },
        "business_rule":{
            "icon": "admin-icon-business_rules",
            "ui_text": I18n.t("js_translations.business_rules.title"),
            "url": "/admin/{module_name}business_rules/{id}/edit",
            "url_esm": "/ws/{workspace_id}/admin/{module_name}business_rules/{id}/edit"
        },
        "helpdesk/tag": {
            "icon": "admin-icon-tags",
            "ui_text": I18n.t("js_translations.sandbox.tag"),
            "url" : "/helpdesk/tags",
            "url_esm" : "/ws/{workspace_id}/admin/tags"
        },
        "itil/business_object":{
            "icon": "admin-icon-business_object",
            "ui_text": I18n.t("js_translations.business_objects"),
            "url": "/a/admin/custom_objects/{id}",
            "url_esm": "/ws/{workspace_id}/a/admin/custom_objects/{id}"
        },
        "itil/credentials":{
            "icon": "admin-icon-credential",
            "ui_text": I18n.t("js_translations.credentials.title"),
            "url": "/admin/credentials",
            "url_esm": "/ws/{workspace_id}/admin/credentials"
        },
        "ticket_task_form":{
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.sandbox.service_form.ticket_task_form"),
            "url": "/itil/form_fields/ticket#task_fields"
        },
        "problem_task_form":{
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.sandbox.service_form.problem_task_form"),
            "url": "/itil/form_fields/problem#task_fields"
        },
        "change_task_form":{
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.sandbox.service_form.change_task_form"),
            "url": "/itil/form_fields/change#task_fields"
        },
        "release_task_form":{
            "icon": "admin-icon-form-fields",
            "ui_text": I18n.t("js_translations.sandbox.service_form.release_task_form"),
            "url": "/itil/form_fields/release#task_fields"
        },
        "document_template":{
            "icon": "admin-icon-document_templates",
            "ui_text": I18n.t("js_translations.sandbox.document_template.name"),
            "url_esm": "/ws/{workspace_id}/a/admin/document-templates/{id}/edit"
        },
    },

    URL_LIST: {
        CREATE_SANDBOX_API_URL: "/sandbox/",
        DESTROY_SANDBOX_API_URL: "/sandbox/destroy",
        REGENERATE_DIFF_API_URL: "/sandbox/regenerate_diff",
        CREATION_STATUS_API_URL: "/sandbox/status?operation=account_creation",
        DIFF_STATUS_API_URL: "/sandbox/status?operation=diff_calculation",
        VALIDATE_STATUS_API_URL: "/sandbox/status?operation=validate_sandbox",
        DESTROY_STATUS_API_URL: "/sandbox/status?operation=destroy_sandbox",
        SYNC_STATUS_API_URL: "/sandbox/status?operation=sync_sandbox",
        DIFF_API_URL: "/sandbox/diff",
        SYNC_API_URL: "/sandbox/sync",
        RESYNC_API_URL: "/sandbox/resync",
        VALIDATE_SYNC_API_URL: "/sandbox/validate_sync",
        SYNC_LOG_API_URL: "/sandbox/sync_logs",
        SYNC_DIFF_API_URL: "/sandbox/{id}/sync_diff",
        ADMIN_SANDBOX_URL: "/admin/sandbox",
        DIFF_PAGE_URL: "/admin/sandbox/diff",
        SYNC_DIFF_URL: "/admin/sandbox/{id}/sync_diff",
        RESOLVE_CONFLICT_URL: "/sandbox/resolve_conflict"
    },

    IGNORE_COLUMNS: {
        'agent': ['user_id',
                    'text_uc01',
                    'text_uc01___agent_preferences___freshchat_restore_id', 
                    'text_uc01___password_expiry_date',
                    'crypted_password',
                    'password_salt',
                    'email',
                    'active',
                    'points',
                    'business_calendar_id'],
        'user': ['user_id',
                    'text_uc01',
                    'crypted_password',
                    'password_salt',
                    'business_calendar_id'],
        'user_email': ['id', 'user_id'],
        'cmdb/location': ['ancestry_depth'],
        'workflow/wf_base': ['additional_config', 'last_updated_user_id', 'data', 'parent_id'],
        'state_machine/state_flow': ['data'],
        'helpdesk/tag':['tag_uses_count'],
        'helpdesk/picklist_value': ['display_id'],
        'itil/picklist_value': ['display_id'],
        'cmdb/config_item': ['roots_ref_id', 'display_id']
    },

    FIELD_ARRAY: ['contact_field', 'helpdesk/ticket_field', 'itil/change_field', 'itil/problem_field', 'itil/release_field', 'itil/shared_picklist_value', 'itil/form_fields', 'helpdesk/ticket_source', 'itil/change_analysis_field', 'helpdesk/field_choice_ws_mapping'],

    ITIL_CUSTOM_FIELD_LIST: ['itil/change_field', 'itil/problem_field', 'itil/release_field', 'itil/change_analysis_field'],
    TPCR_CUSTOM_FIELD_LIST: ['itil/change_field', 'itil/problem_field', 'itil/release_field', 'itil/change_analysis_field', 'helpdesk/ticket_field'],

    MSP_COLUMN_LIST: {
        'department_form': ['fields'],
        'user': ['helpdesk_agent', 'added', 'deleted'],
        'agent': ['helpdesk_agent'],
        'itil/department': ['name', 'head_id', 'added', 'deleted', 'members'],
        'helpdesk/ticket_field': ['label_in_portal', 'required_in_portal', 'editable_in_portal'],
        'itil/form_fields': ['label_in_portal', 'required_in_portal', 'editable_in_portal'],
        'contact_field': ['required_in_portal', 'label_in_portal'],
        'modules': ['department_form', 'itil/department', 'user', 'agent', 'helpdesk/ticket_field', 'itil/form_fields', 'contact_field']
    },
    PLANNING_FIELDS_ID_LIST: ['-1','-2','-3','-4'],
    PLANNING_FIELDS_MAPPING: {
        '-1': I18n.t("js_translations.change_lifecycle.planning_fields.change_reason"),
        '-2': I18n.t("js_translations.change_lifecycle.planning_fields.change_impact"),
        '-3': I18n.t("js_translations.change_lifecycle.planning_fields.change_plan"),
        '-4': I18n.t("js_translations.change_lifecycle.planning_fields.backout_plan")
    },
    BUSINESSRULE_FORM_TYPE: {
        '1': "New Form",
        '2': "Edit Form",
        '3': "New Form and Edit Form"
    },
    BUSINESSRULE_USER_TYPE : {
        '1': "Agent",
        '2': "Requester",
        '3': "Both"
    },
    BUSINESS_FUNCTION_VALUES: {
        it: 'IT',
        infosec: 'Infosec',
        hr: 'HR',
        finance:'Accounting & Finance',
        facilities: 'Facility/Office Administration',
        marketing: 'Sales & Marketing',
        legal: 'Legal',
        supply_chain_or_operations: 'Supply Chain/Operations',
        others: 'Others'
    },
    COLUMN_MAPPING: {
        'Reporting Manager': 'long_uc01'
    },
    SERVICE_FORM_MODULES: ['ticket_task_form', 'problem_task_form', 'change_task_form', 'release_task_form'],
    TASK_FORM_MODULE_MAPPING: {
        'ticket_task_form':  5,
        'problem_task_form': 7,
        'change_task_form':  6,
        'release_task_form': 8

    },
    SYNC_SOURCE_COLUMN_MAP: {
        'helpdesk/sla_policy': ['helpdesk/sla_detail'],
        'helpdesk/ticket_field': ['helpdesk/picklist_value', 'helpdesk/nested_ticket_field', 'helpdesk/section_field', 'helpdesk/ticket_status', 'helpdesk/ticket_source'],
        'contact_field': ['contact_field_choice'],
    },
    CONFIRM_CHANGES_COMPLETED_STATUS: 2,
    CONFIRM_CHANGES_ERROR_STATUS: 3,
    DISPLAY_ID_MAPPER_KEY: 'display_id_mapper',
    MOD_MAP_KEY: 'mod_map',
    TASK_STATUS: 'Status'
};
