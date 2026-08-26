/**
 * MODULE : Business Rules Configurations
 *
 * @author: Vasanth S<vasanth.swaminathan@freshworks.com>, Ruthra S<ruthradevi.sankaranarayanan@freshworks.com>
 */

jQuery(document).ready(function () {
const SUB_FORM_SERIALIZE_MAPPING = {
  move_form: "entity_to_move",
};
window.BR_COMMON_CONSTANT = {
    NEW: 'new',
    EDIT: 'edit',
    LIST: 'list',
    CLONE: 'clone',
    AGENT: 'agent',
    REQUESTER: 'requester',
    NEW_FORM: 'new_form',
    EDIT_FORM: 'edit_form',
    BOTH: 'both',
    TEMPLATES: HBSUtils.getTemplates('business_rule/'),
    CURRENT_ENTITY: "current_entity",
    USER: "current_user",
    SYSTEM: "system",
    WORKSPACE: "workspace",
    MAX_CONDITION_LIMIT: 20,
    MAX_ACTION_LIMIT: 20,
    CONDITION_OPERATORS: {
        'text': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with", "is_empty", "is_not_empty"],
        'paragraph': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
        'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
        'nestedlist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
        'numeric': ["is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty"],
        'date': ["is_in_the_range"],
        'checkbox': ['is'],
        'no_value': ["is_empty", "is_not_empty"],
        'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty'],
        'multiselect_choicelist_not_empty': ['is', 'is_not', 'includes', 'does_not_include'],
        'ws_operator_list': ['includes', 'does_not_include']
    },
    UI_ACTIONS: ['show', 'hide', 'enable', 'disable', 'mandate', 'unmandate', 'populate', 'remove'],
    BACKEND_ACTIONS: ['enable', 'disable', 'mandate', 'unmandate', 'populate', 'remove'],
    SEARCHABLE_FIELDS: ['agent', 'department_id', 'department_ids', 'reporting_manager_id', 'requester_id', 'requesters', 'assets','agents', 'departments', 'all_users', 'locations'],
    NOT_ITIL_FIELDS: ['attachment_ids'],
    DISABLE_ACTION_FIELDS: ['search_requester','search_cc'],
    CURRENT_ENTITY_FIELDS: ["description_html", "planned_effort"],
    PATCH_FIELD_MAPPINGS: {"email": "requester_id"},
    REQUESTER_USER_FIELDS: ["requester_group_ids"],
    AGENT_TICKET_FIELDS: ["source"],
    AGENT_USER_FIELDS: ["role_ids", "group_ids"],
    AGENT_CHANGE_FIELDS: ["change_window_id"],
    LOOKUP_FIELD_TYPES: ["custom_lookup_bigint", "custom_multi_lookup", "custom_lookup"],
    SR_TICKET_FIELDS: {
      label: I18n.t('js_translations.business_rules.filter_component.ticket'),
      name: 'ticket',
      choices: {'description_html': I18n.t('js_translations.common.description')},
    },
    SR_ITEM_FIELDS: {
      label: I18n.t('js_translations.business_rules.filter_component.service_request'),
      name: "service_request",
    },
    ALLOWED_ACTION_FIELDS_CONFIGURATION: {
        NEW_FORM_FIELDS: ["search_requester", "search_cc"],
        REQUESTER_FIELDS: ["search_requester", "search_cc"]
    },
    ACTION_SUB_FORM_MAPPING: {
        serialize: Object.assign({}, BRSubFormConfig.moveForm.getSerialize()),
        normalize: Object.assign({}, BRSubFormConfig.moveForm.getNormalize())
    },
    MOVE_FORM: BRSubFormConfig.moveForm,
    CONDITION_SUB_FORM_MAPPING: {
        serialize: SUB_FORM_SERIALIZE_MAPPING,
        normalize: Object.fromEntries(
            Object.entries(SUB_FORM_SERIALIZE_MAPPING).map(([k, v]) => [v, k])
        )
    },
    MSP_RESTRICTED_NOT_ITIL_FIELDS: ['approval_request'], // approval_request is not applicable for MSP
    GLOBAL_WORKSPACE_RESTRICTIONS_IN_MSP: {
        DEFAULT_FIELDS: new Set(['department_id', 'workspace_id']), 
        DATA_SOURCES: new Set(['locations', 'requesters', 'departments', 'all_users'])
    },
    ITIL_BR_BASE_URL: '/itil-business-rule',
    HIDE_ADVANCED_SETTINGS_CTA: true
};

window.TICKET_BUSINESS_RULE_CONSTANTS = _.extend({}, BR_COMMON_CONSTANT, {
    COLLECTION_URL: "/business_rules",
    REDIRECT_URL: '/admin/business_rules',
    NEWPAGE_URL: '/admin/business_rules/new',
    BR_TYPE: "ticket",
    ALL_MODULES:["ticket", "current_user", "current_entity"],
    INCLUDE_SYSTEM_MODULE: true,
    TICKET_TYPE_FIELD: 'ticket_type',
    NEW_FORM_FIELDS: ["subject", "requester_id", "description_html", "planned_effort"],
    EDIT_FORM_FIELDS: ["ticket_type", "requester_id", "description_html", "planned_effort"],
    ALLOWED_ACTION_FIELDS_CONFIGURATION: {
        AGENT_FIELDS: ["resolution_notes_data"],
        NEW_FORM_FIELDS: ["search_requester"],
        EDIT_FORM_FIELDS: ["resolution_notes_data"],
        REQUESTER_FIELDS: ["search_requester", "search_cc"]
    },
    CURRENT_ENTITY_FIELDS: ["description_html", "planned_effort"],
    PATCH_FIELD_MAPPINGS: {"email": "requester_id"},
    SEARCHABLE_FIELDS: ['agent', 'department_id', 'department_ids', 'reporting_manager_id', 'requester_id', 'responder_id'],
    NOT_ITIL_FIELDS: ['attachment_ids', 'approval_request', 'tags', 'fulfill_request'],
    FILTER_CONDITION_PATCH : {
        //choices will get auto populated from meta - BusinessRuleConfig
        choices: {},
        dom_type: "dropdown_blank",
        field_type: "multiselect_choicelist_not_empty",
        label: I18n.t('js_translations.business_rules.fields.approval_status'),
        name: "approval_status"
    },
    ASSOCIATIONS: ['config_item_ids'],
    // TAB_FIELDS: Appears in Show, Hide actions only
    TAB_FIELDS: ['tasks'],
    // CTA_ACTION_FIELDS: Appears in Enable, Disable actions only
    CTA_ACTION_FIELDS: ['add_task', 'edit_task', 'delete_task'],
    BR_SYSTEM_ACTIONS: ['add_service_item','edit_service_item','add_child_ticket'],
    SUPPORT_BR_SYSTEM_ACTIONS: ['edit_service_item'],
    ADD_CHILD_TICKET_ACTION: 'add_child_ticket',
    MOVE_ENTITY_WS_ACTION: 'move_entity_ws',
    NEW_FORM_ONLY_SUPPORTED_FIELDS: ['workspace_id'],
    HIDE_ADVANCED_SETTINGS_CTA: false,
});

window.CHANGE_BUSINESS_RULE_CONSTANTS = _.extend({}, BR_COMMON_CONSTANT, {
    COLLECTION_URL: "/change_business_rules",	
    REDIRECT_URL: '/admin/business_rules?module=change',	
    NEWPAGE_URL: '/admin/change_business_rules/new',
    BR_TYPE: "change",	
    ALL_MODULES:["change", "current_user", "current_entity"],
    CHANGE_TYPE_FIELD: 'change_type',
    NEW_FORM_FIELDS: ["subject", "requester_id", "description_html","planned_effort"],
    EDIT_FORM_FIELDS: ["requester_id", "description_html", "planned_effort"],
    DISABLE_REQUESTER_EXECUTE_ON_OPTION: [],
    CHANGE_PLANNING_FIELDS_NAME: ['default_backout_plan', 'default_change_impact', 'default_change_plan', 'default_change_reason', 'planning_field'],
    NOT_ITIL_FIELDS: ['attachment_ids', 'approval_request'],
    ASSOCIATIONS: ['config_item_ids'],
    // TAB_FIELDS: Appears in Show, Hide actions only
    TAB_FIELDS: ['tasks'],
    // CTA_ACTION_FIELDS: Appears in Enable, Disable actions only
    CTA_ACTION_FIELDS: ['add_task', 'edit_task', 'delete_task'],
    ALLOWED_ACTION_FIELDS_CONFIGURATION: {
        AGENT_FIELDS: ["change_window_id"]
    },
    MOVE_ENTITY_WS_ACTION: 'move_entity_ws',
    NEW_FORM_ONLY_SUPPORTED_FIELDS: ['workspace_id'],
    HIDE_ADVANCED_SETTINGS_CTA: false,
});

window.PROBLEM_BUSINESS_RULE_CONSTANTS = _.extend({}, BR_COMMON_CONSTANT, {
    COLLECTION_URL: '/configs',
    REDIRECT_URL: '/admin/business_rules?module=problem',
    NEWPAGE_URL: '/admin/problem_business_rules/new',
    BR_TYPE: 'problem',
    USE_ITIL_URL: true,
    ALL_MODULES: ['problem', 'current_user', 'current_entity'],
    INCLUDE_SYSTEM_MODULE: true,
    // NEW_FORM_FIELDS: When form type is NOT "New Form", these fields are removed from condition options
    NEW_FORM_FIELDS: ['subject', 'requester_id', 'description_html', 'planned_effort'],
    // EDIT_FORM_FIELDS: When form type is NOT "Edit Form", these fields are removed from condition options
    EDIT_FORM_FIELDS: ['requester_id', 'description_html', 'solution', 'workaround', 'problem_impact', 'problem_symptom', 'problem_cause', 'planned_effort'],
    DISABLE_REQUESTER_EXECUTE_ON_OPTION: [],
    APPLY_TO_AGENTS_ONLY: true, // Disable "Applies to" option in New/Edit form
    NOT_ITIL_FIELDS: ['attachment_ids'],
    ASSOCIATIONS: ['config_item_ids'],
    // TAB_FIELDS: Appears in Show, Hide actions only
    TAB_FIELDS: ['tasks'],
    // CTA_ACTION_FIELDS: Appears in Enable, Disable actions only
    CTA_ACTION_FIELDS: ['add_task', 'edit_task', 'delete_task'],
    // action dropdown choices
    ALLOWED_ACTION_FIELDS_CONFIGURATION: {
        // Only available on "Edit Form"
        EDIT_FORM_FIELDS: ['solution', 'workaround', 'problem_impact', 'problem_symptom', 'problem_cause']
    },
    MOVE_ENTITY_WS_ACTION: 'move_entity_ws',
    NEW_FORM_ONLY_SUPPORTED_FIELDS: ['workspace_id'],
    HIDE_ADVANCED_SETTINGS_CTA: false
});

// Base constant for all task business rules (Ticket Task, Change Task, Problem Task)
window.TASK_BR_COMMON_CONSTANT = _.extend({}, BR_COMMON_CONSTANT, {
    COLLECTION_URL: '/configs',
    USE_ITIL_URL: true,
    INCLUDE_SYSTEM_MODULE: true,
    NEW_FORM_FIELDS: [],
    EDIT_FORM_FIELDS: [],
    HIDE_APPLIES_TO: true, // Hide "Applies to" field completely
    NOT_ITIL_FIELDS: [],
    ASSOCIATIONS: [],
    ALLOWED_ACTION_FIELDS_CONFIGURATION: {
        EDIT_FORM_FIELDS: []
    }
});

window.TICKET_TASK_BUSINESS_RULE_CONSTANTS = _.extend({}, TASK_BR_COMMON_CONSTANT, {
    REDIRECT_URL: '/admin/business_rules?module=ticket_task',
    NEWPAGE_URL: '/admin/ticket_task_business_rules/new',
    BR_TYPE: 'ticket_task',
    ALL_MODULES: ['ticket_task', 'current_user', 'current_entity'],
    CURRENT_ENTITY_FIELDS: ['description', 'planned_effort', 'due_date']
});

window.CHANGE_TASK_BUSINESS_RULE_CONSTANTS = _.extend({}, TASK_BR_COMMON_CONSTANT, {
    REDIRECT_URL: '/admin/business_rules?module=change_task',
    NEWPAGE_URL: '/admin/change_task_business_rules/new',
    BR_TYPE: 'change_task',
    ALL_MODULES: ['change_task', 'current_user', 'current_entity'],
    CURRENT_ENTITY_FIELDS: ['description', 'planned_effort', 'due_date']
});

window.PROBLEM_TASK_BUSINESS_RULE_CONSTANTS = _.extend({}, TASK_BR_COMMON_CONSTANT, {
    REDIRECT_URL: '/admin/business_rules?module=problem_task',
    NEWPAGE_URL: '/admin/problem_task_business_rules/new',
    BR_TYPE: 'problem_task',
    ALL_MODULES: ['problem_task', 'current_user', 'current_entity'],
    CURRENT_ENTITY_FIELDS: ['description', 'planned_effort', 'due_date']
});
    
window.SR_BUSINESS_RULE_CONSTANTS = _.extend({}, BR_COMMON_CONSTANT, {
    CONDITION_OPERATORS: {
        'text': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with", "is_empty", "is_not_empty"],
        'paragraph': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
        'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
        'nestedlist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
        'numeric': ["is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty"],
        'date': [ 
                  { groupName: 'relative_values', options: ['exactly_ago','exactly_away','atleast_ago','atleast_away','not_exactly_ago','not_exactly_away','not_atleast_ago','not_atleast_away']},    
                  { groupName: 'dynamic_values',  options: ["is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty","is_in_the_range"]}
                ],
        'checkbox': ['is'],
        'no_value': ["is_empty", "is_not_empty"],
        'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty']
    },
    COLLECTION_URL: "/service_request_business_rules",	
    REDIRECT_URL: '/admin/business_rules?module=service_request',	
    NEWPAGE_URL: '/admin/service_request_business_rules/new?item_id=',
    BR_TYPE: "service_request",	
    MODULES_FOR_EDIT: ["service_request", "current_user", "requester", "requested_for"],
    ALL_MODULES:["service_request", "current_user", "requester", "requested_for", "current_entity"],
    NEW_FORM_FIELDS: [],
    EDIT_FORM_FIELDS: [],
    HIDE_ADVANCED_SETTINGS_CTA: false,
});

strategyUtils.registerStrategy('business_rules_action_choices', {
    msp: function(context) {
        if(+context.currentWorkspaceId === +context.globalWorkspaceId) {
            return context.choices.filter(choice => {
                const isLookupField = choice.field_type == 'custom_lookup' || choice.field_type == 'custom_multi_lookup';
                return !(
                    BR_COMMON_CONSTANT.GLOBAL_WORKSPACE_RESTRICTIONS_IN_MSP.DEFAULT_FIELDS.has(choice.name) || 
                    (isLookupField && BR_COMMON_CONSTANT.GLOBAL_WORKSPACE_RESTRICTIONS_IN_MSP.DATA_SOURCES.has(choice.data_source))
                );
            });
        }
        return context.choices;
    },
    itsm: function(context) {
        return context.choices;
    }
});

strategyUtils.registerStrategy('business_rules_not_itil_fields', {
    msp: function(context) {
        return context.NOT_ITIL_FIELDS.filter(field => !BR_COMMON_CONSTANT.MSP_RESTRICTED_NOT_ITIL_FIELDS.includes(field));
    },
    itsm: function(context) {
        return context.NOT_ITIL_FIELDS;
    }
});
  
strategyUtils.registerStrategy('search_urls', {
    msp: function(context) {
        const defaultMSPSearchUrls = ItilUtil.getMspSearchUrls(context.current_workspace_id);
        var workspaceParam = Number(context.current_workspace_id)!==1 ? `belongs_to_workspace_id=${context.current_workspace_id}` : '';

        // Extend defaultMSPSearchUrls with business rule specific search configurations
        return Object.assign({}, defaultMSPSearchUrls, {
            // workspace_id: We also support inactive clients in case of business rules
            'workspace_id': '/search/autocomplete/workspaces?q=',
            'workspace_ids': '/search/autocomplete/workspaces?q=',
            // reporting_manager_id: belongs_to_workspace_id query param is required in business rules
            'reporting_manager_id': `/search/autocomplete/requesters?include_workspace=true&${workspaceParam}&q=`,
            // group_ids: missing in defaultMSPSearchUrls
            'group_ids': '/search/autocomplete/agent_groups?q=',
        });
    },
    itsm: {
        'agent' : '/search/autocomplete/agents?q=',
        'department_id' : '/search/autocomplete/departments?q=',
        'department_ids' : '/search/autocomplete/departments?q=',
        'reporting_manager_id' : '/search/autocomplete/requesters?q=',
        'requester_id': '/search/autocomplete/requesters?q=',
        'responder_id': '/search/autocomplete/itil_agents?q='
    }
});

strategyUtils.registerStrategy('br_condition_filter', {
    msp: {
        'constructOptionsWithModuleInfo': ItilUtil.constructOptionsWithClientInfo,
        'getModuleStatusAndName': ItilUtil.getclientStatusAndName,
        'generateCustomLabelForSavedConditions': ItilUtil.handleDeactivatedClient,
        'isMspModule': true,
        'showFullTextForSelectedPill': true,
        'allowEmptyRhs': true,
        'useMspSearch': true,
        'useMspSearchableFields': true,
    },
    itsm: {
        'constructOptionsWithModuleInfo': null,
        'getModuleStatusAndName': null,
        'generateCustomLabelForSavedConditions': null,
        'isMspModule': false,
        'showFullTextForSelectedPill': false,
        'allowEmptyRhs': false,
        'useMspSearch': false,
        'useMspSearchableFields': false,
    }
});

strategyUtils.registerStrategy('ticket_additional_modules', {
    msp: [BR_COMMON_CONSTANT.SYSTEM, BR_COMMON_CONSTANT.WORKSPACE],
    itsm: [BR_COMMON_CONSTANT.SYSTEM]
});

strategyUtils.registerStrategy('searchable_fields', {
    msp: function(context) {
        if(context.BR_TYPE === 'ticket') {
            return context.SEARCHABLE_FIELDS.concat(['workspace_id', 'location_id', 'group_ids', 'workspace_ids', 'requester_group_ids'])
        }
        return context.SEARCHABLE_FIELDS
    },
    itsm: function(context) {
        return context.SEARCHABLE_FIELDS
    }
});

// utility singleton object for data conversion between rule engine vs filter component
window.brUtil = {
    BUSINESS_RULE_CONSTANTS: {}, // set business rule constant(like TICKET_BUSINESS_RULE_CONSTANTS)
    cmdbFeaturePresent: false,
    isMoveWorkspaceEnabled: function() {
        return BRSubFormConfig.moveForm.supportedModules.includes(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE);
    },
    // Converts filter data into action data. i.e. find "ticket" data from conditionData and copy to actionData, thus avoid making a network call.
    fillActionData: function(conditionData){
        // find ticket object
        var conditionDataClone = brUtil.cloneObject(conditionData);
        var ticketProperties = _.find(conditionDataClone, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE});
        var moveFormConstant = brUtil.BUSINESS_RULE_CONSTANTS.MOVE_FORM;
        // whitelist actions
        strategyUtils.requireStrategy('business_rules_action_choices', (choices) => {
            ticketProperties.choices = _.reject(choices, function(obj){return obj.ignore_action});
        }, {
            choices: ticketProperties.choices,
            currentWorkspaceId: this.metaData.current_workspace_id,
            globalWorkspaceId: this.metaData.global_workspace_id
        });
        var fieldHash = {};
        var dropdownHash = {};
        var dropdownOptionsHash = {};
        var showHideFieldHash = {};
        var nestedFields = {};
        var lookupFields = {};
        var workspaceIdField;
        // fieldHash to have a object mapped field name with it's label
        ticketProperties.choices.forEach(function(field){
            //approval_status/workspace_id field is only to be displayed in filter conditions
            if(field.name === "approval_status"){
                return;
            }
            workspaceIdField = field.name === 'workspace_id';
            let fieldLabel;
            if (brUtil.isMoveWorkspaceEnabled() && moveFormConstant.actionSupportedFields[brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE].includes(field.name)) {
                fieldLabel = I18n.t(`js_translations.business_rules.fields.${brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE}.` + field.name);
            } else {
                fieldLabel = field.label;
            }

            // Check if field is a formula field (only supports show/hide)
            var isFormulaField = field.formula === true;

            if(!workspaceIdField){
                showHideFieldHash[field.name] = fieldLabel;
            }

            if (field.dom_type === 'dropdown' || field.dom_type === 'dropdown_blank' || field.dom_type === 'multi_select_dropdown' || field.dom_type === "multi_lookup"){
                
                // Include workspace field for esm
                dropdownHash[field.name] = fieldLabel;

                if(field.field_type === 'custom_dropdown'){
                    dropdownOptionsHash[field.name] = field.cust_choices;     
                }else if(field.field_type === 'default_category' || field.field_type === 'nested_field'){
                    dropdownOptionsHash[field.name] = field.nested_choices;
                    nestedFields[field.name] = field.nested_levels;
                }else{
                    dropdownOptionsHash[field.name] = field.choices;
                }
                
            }
            if(_.include(brUtil.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES, field.field_type) && (brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'service_request' || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'ticket' || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change')){
                lookupFields[field.name] = field.data_source;
                dropdownHash[field.name] = fieldLabel;
                dropdownOptionsHash[field.name] = field.choices;
            }
            if(field.field_type !== "custom_content" && field.field_type !== "custom_static_rich_text" && !workspaceIdField && !isFormulaField){
              fieldHash[field.name] = fieldLabel;
            }
        });
        
        strategyUtils.requireStrategy('business_rules_not_itil_fields', (notItilFields) => {
            // special actions - attachments
            notItilFields.forEach(function(item_name) {
                    if (item_name == "approval_request" || item_name === 'fulfill_request'){
                        // If the wf_quick_wins flags is NOT Enabled then DONOT push "Fulfill request action" option to the list
                        
                        showHideFieldHash[item_name] = I18n.t("js_translations.business_rules.fields."+item_name);
                        return;
                    }
                    var fieldItemName = I18n.t("js_translations.business_rules.fields." + item_name);
                    fieldHash[item_name] = fieldItemName;
                    showHideFieldHash[item_name] = fieldItemName;
                }
            );
        }, {
            NOT_ITIL_FIELDS: brUtil.BUSINESS_RULE_CONSTANTS.NOT_ITIL_FIELDS
        });

        moveFormBrUtil.fillUpActionData({dropdownHash, dropdownOptionsHash, fieldHash, showHideFieldHash, conditionDataClone});

        if(brUtil.br_system_action_control_feature_enabled && brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS){
            if(brUtil.service_catalog_enabled){
                brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS.forEach(function (item_name) {
                    showHideFieldHash[item_name] = I18n.t("js_translations.business_rules.fields." + item_name);
                });
            }else{
                showHideFieldHash[brUtil.BUSINESS_RULE_CONSTANTS.ADD_CHILD_TICKET_ACTION] = I18n.t("js_translations.business_rules.fields." + brUtil.BUSINESS_RULE_CONSTANTS.ADD_CHILD_TICKET_ACTION);
            }
        }
        if (brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'service_request'){
            jQuery.each( ticketProperties.bundled_items, function(key, value){
                ticketProperties.bundled_items[key] = value + "<span class = 'bundle-postfix'> - bundle </span>";
            });
            fieldHash = _.extend(ticketProperties.bundled_items, fieldHash);
            showHideFieldHash = _.extend(showHideFieldHash, ticketProperties.bundled_items);
        }

        // Adding workspace field for populate/remove options.
        dropdownHash = _.extend({}, dropdownHash);

        var actions = brUtil.BUSINESS_RULE_CONSTANTS.UI_ACTIONS;
        var actionData = [];
        // Add all the ticket fields under the action.
        actions.forEach(function (action) {
            var actionHash = {};
            actionHash.name = action;
            actionHash.label = I18n.t('js_translations.business_rules.action_type.' + action);
            actionHash.field_type = 'no_operator_multiselect';
            var isD42Powered = brUtil.itam_powered_from_device42;
            switch (action) {
                case "show":
                case "hide":
                    actionHash.choices = showHideFieldHash;
                    if (brUtil.cmdbFeaturePresent) {
                        brUtil.BUSINESS_RULE_CONSTANTS.ASSOCIATIONS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t(`js_translations.business_rules.fields.${isD42Powered ? 'd42.' : ''}${item_name}`);
                        });
                    }
                    if (brUtil.itsm_task_business_rule_enabled && brUtil.BUSINESS_RULE_CONSTANTS.TAB_FIELDS) {
                        brUtil.BUSINESS_RULE_CONSTANTS.TAB_FIELDS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t("js_translations.business_rules.fields." + item_name);
                        });
                    }
                    if (brUtil.isGlobalWsInMultiWsAcc() && brUtil.isMoveEntityWsActionEnabled() && brUtil.isMoveWorkspaceEnabled()) {
                        actionHash.choices[brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION] = I18n.t(`js_translations.business_rules.fields.${brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE}.` + brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION);
                    }
                    break;
                case "mandate":
                case "unmandate":
                    actionHash.choices = JSON.parse(ItilUtil.protoJSONStringify(fieldHash));
                    if (brUtil.cmdbFeaturePresent) {
                        brUtil.BUSINESS_RULE_CONSTANTS.ASSOCIATIONS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t(`js_translations.business_rules.fields.${isD42Powered ? 'd42.' : ''}${item_name}`);
                        });
                    }
                    break;
                case "remove":
                    actionHash.field_type = 'from_operator_dropdown';
                    actionHash.choices = dropdownHash;
                    actionHash.options = dropdownOptionsHash;
                    actionHash.nestedFields = nestedFields;
                    actionHash.lookupFields = lookupFields;
                    actionHash.module_name = brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
                    break;
                case "populate":
                    actionHash.field_type = 'for_operator_dropdown';
                    actionHash.choices = dropdownHash;
                    actionHash.options = dropdownOptionsHash;
                    actionHash.nestedFields = nestedFields;
                    actionHash.lookupFields = lookupFields;
                    actionHash.module_name = brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
                    break;
                default:
                    actionHash.choices = JSON.parse(ItilUtil.protoJSONStringify(fieldHash));
                    if (brUtil.cmdbFeaturePresent) {
                        brUtil.BUSINESS_RULE_CONSTANTS.ASSOCIATIONS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t(`js_translations.business_rules.fields.${isD42Powered ? 'd42.' : ''}${item_name}`);
                        });
                    }
                    if(brUtil.br_system_action_control_feature_enabled && brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS){
                        brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t("js_translations.business_rules.fields." + item_name);
                        });
                    }
                    if (brUtil.itsm_task_business_rule_enabled && brUtil.BUSINESS_RULE_CONSTANTS.CTA_ACTION_FIELDS) {
                        brUtil.BUSINESS_RULE_CONSTANTS.CTA_ACTION_FIELDS.forEach(function (item_name) {
                            actionHash.choices[item_name] = I18n.t("js_translations.business_rules.fields." + item_name);
                        });
                    }
                    if (brUtil.isGlobalWsInMultiWsAcc() && brUtil.isMoveEntityWsActionEnabled() && brUtil.isMoveWorkspaceEnabled()) {
                        actionHash.choices[brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION] = I18n.t(`js_translations.business_rules.fields.${brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE}.` + brUtil.BUSINESS_RULE_CONSTANTS.MOVE_ENTITY_WS_ACTION);
                    }
            }

            if(action === "disable") {
                if(['ticket', 'service_request'].includes(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE)) {
                    actionHash.choices = JSON.parse(ItilUtil.protoJSONStringify(actionHash.choices));
                    brUtil.BUSINESS_RULE_CONSTANTS.DISABLE_ACTION_FIELDS.forEach(function (item_name) {
                        actionHash.choices[item_name] = I18n.t("js_translations.business_rules.fields." + item_name);
                    });
                }
            }

            actionData.push(actionHash);
        });
        return actionData;
    },
    isGlobalWsInMultiWsAcc: function(){
        if (brUtil.multi_workspace_mode && brUtil.metaData['current_workspace_id'] == brUtil.metaData['global_workspace_id']) {
            return true;
        }
    },
    isMoveEntityWsActionEnabled: function(){
        let modules = ['ticket', 'change']
        if (brUtil.isMoveWorkspaceEnabled() && brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'problem') {
            modules.push('problem');
        }
        return modules.includes(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE);
    },
    getLookupFields: function(fieldData){
        var fieldDataClone = brUtil.cloneObject(fieldData);
        var ticketProperties = _.find(fieldDataClone, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE});
        ticketProperties.choices = _.reject(ticketProperties.choices, function(obj){return obj.ignore_action});
        var lookupFields = {};
        ticketProperties.choices.forEach(function(field){
            if((brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'service_request' || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'ticket' || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change')  && _.include(brUtil.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES, field.field_type)){
                lookupFields[field.name] = field.data_source;
            }
        });
        return lookupFields;
    },

    /**
     * Extracts lookup field options from field data for business rule configuration
     * 
     * The function is used in business rule setup to identify custom lookup fields
     * of d42 datasources that can be configured in business rule actions.
     * 
     */
    getLookupFieldsOptions: function(fieldData) {
        var lookupFields = {};
        var fieldDataClone = brUtil.cloneObject(fieldData);
        var ticketProperties = _.find(fieldDataClone, function(obj){ 
            return obj.name === brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
        });
        ticketProperties.choices = _.reject(ticketProperties.choices, function(obj){
            return obj.ignore_action;
        });

        ticketProperties.choices.forEach(function(field){
            // Check if current BR type supports lookup fields and if field is a lookup type
            var supportedBRTypes = ['service_request', 'ticket', 'change'].includes(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE);
                                   
            var isLookupFieldType = brUtil.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES.includes(field.field_type);
            
            if(supportedBRTypes && isLookupFieldType){
                lookupFields[field.name] = field.data_source_field_options;
            }
        });
        
        return lookupFields;
    },
    getDatePlaceholders: function(fieldData){
        var fieldDataClone = brUtil.cloneObject(fieldData);
        fieldDataClone.each(function(obj){
            obj.choices = _.filter(obj.choices, function(obj){return obj.dom_type === "date"});
        });
        fieldDataClone = _.reject(fieldDataClone, function(obj){return obj.name == "system"});
        system_fields = {
            choices: [{
                choices: {},
                dom_type: "date",
                field_type: "custom_date",
                label: I18n.t('js_translations.business_rules.filter_component.current_date'),
                name: "current_date"
            }],
            label: I18n.t('js_translations.change_lifecycle.system'),
            multilevel: true,
            name: "system"
        }
         fieldDataClone.push(system_fields);
        return fieldDataClone;
    },
    // Converts the condition data saved in DB to the format required by filter component
    convertCondDataToWidget: function(savedCond){
        var formattedData = [];
        savedCond.each(function(condition) {
            formattedData.push({
                'name': condition.name,
                'operator': condition.operator,
                'value': condition.value,
                'parent_name': brUtil.BUSINESS_RULE_CONSTANTS.CONDITION_SUB_FORM_MAPPING.normalize[condition.evaluate_on] || condition.evaluate_on
            });
        });
        return formattedData;
    },
    // Converts condition data obtained from filter component, to database save-able format
    convertCondDataToSave: function(conditionData, modulesData){
        var condToSave = [];
        self.modules_data = modulesData;
        conditionData.each(function(condition) {
            if(condition.name!=undefined){
                var ms_field;
                // check
                var condition_val = {
                    "name": condition.name,
                    "operator": condition.operator,
                    "value": condition.value,
                    "evaluate_on": brUtil.BUSINESS_RULE_CONSTANTS.CONDITION_SUB_FORM_MAPPING.serialize[condition.parent_name] || condition.parent_name
                };
                if(condition.field_type === "custom_multi_select_dropdown" || ((brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === "ticket" || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === "change") && _.include(brUtil.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES, condition.field_type))) {
                    module_obj = _.find(modules_data, function (obj) { return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE });
                    ms_field = _.find(module_obj.choices, function (obj) { return obj.name == condition.name; });
                    if(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE == "service_request"){
                    condition_val = jQuery.extend(condition_val, { "getter": "multi_select_field", "column_name": ms_field.column_name });
                    }
                    else if((brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE == "ticket" || brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE == "change") && _.include(brUtil.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES, condition.field_type)){
                        var getter = (condition.field_type == 'custom_lookup') ? 'lookup_fields' : 'multi_select_fields';
                        condition_val = jQuery.extend(condition_val, { "getter": getter, "column_name": ms_field.column_name, 'data_source': condition.data_source, 'field_type': condition.field_type });
                    }
                    else{
                        condition_val = jQuery.extend(condition_val, { "getter": "multi_select_fields", "column_name": ms_field.column_name });
                    }
                }
                if(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE == "service_request"){
                    condition_val.field_type = condition.field_type;
                    if(condition.field_type === "custom_lookup_bigint" || condition.field_type === "custom_multi_lookup"){
                        condition_val.data_source = condition.data_source;
                        condition_val.getter = "lookup_field";
                    }if(condition.field_type === "custom_date" && condition.placeholder){
                        condition_val.placeholder = condition.placeholder;
                    }
                }
                if(condition_val.operator === 'is_in_the_range' && (typeof(condition_val.value) === 'string')){
                    formattedValue = condition_val.value.split('-').map(date => date.trim());;
                    condition_val.value = formattedValue;
                }
                condToSave.push(condition_val);
            }
        });
        return condToSave;
    },
    renderErrorMessage: function(filter, errorMessage){
        filter.parent().find('.filter-error').remove();
        filter.addClass('error');
        filter.parent().append('<label class="filter-error">'+errorMessage+'</label>');
    },

    /** 
     * Common function for rendering
     * - New Page
     * - Edit Page
     * - Clone page
     * @param {String} pageType
     * @param {Object} brRecord
     * @param {Object} metaData
    */
    renderPageCallback: function(response, pageType, brRecord, metaData) {
        var configObj;
        brRecord = brRecord || null;
        metaData = metaData || null;
        pageType = pageType.toUpperCase();
        moveFormBrUtil.addFormdata(response);
        BRConfigDataTransformer.normalizeActionData(brRecord, brUtil.BUSINESS_RULE_CONSTANTS.ACTION_SUB_FORM_MAPPING.normalize);
        configObj = new BusinessRuleConfig(brUtil.BUSINESS_RULE_CONSTANTS[pageType], brRecord, response, metaData, brUtil.BUSINESS_RULE_CONSTANTS);
        jQuery("#br_form").submit(function (e) {
            e.preventDefault();
            if(jQuery(this).valid()){
                configObj.submitFn();
            }
        });
    },
    load: function(callbackFn, pageType, brRecord, metaData){
        var data = { modules: brUtil.BUSINESS_RULE_CONSTANTS.ALL_MODULES, item_workspace_id: metaData.workspace_id, include: "current_user_req_groups"};
        if(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === "service_request"){
            data.item_id = metaData.item_id;
        }

        if (brUtil.BUSINESS_RULE_CONSTANTS.INCLUDE_SYSTEM_MODULE) {
            // In MSP mode, the workspace module is automatically added by the API at the global level,
            // so we only need to add the SYSTEM module to the query params
            data.modules = data.modules.concat([brUtil.BUSINESS_RULE_CONSTANTS.SYSTEM])
        }

        // Fire an ajax call to load fields meta for condition and action widget, and then load new/edit pagee
        privateApiAjax({
            url: brUtil.businessRuleUrl(metaData.current_workspace_id, brUtil.BUSINESS_RULE_CONSTANTS, '/filter_component_source_data'),
            type: 'get',
            data: data,
            success: function(response){
                callbackFn(response, pageType, brRecord, metaData);
            }
        });
    },
    isBackendRule: function(){
        return jQuery("#backend").is(":checked");
    },
    isValidationRule: function(){
        return jQuery("#validate_radio").is(':checked');
    },
    isAgentSelected: function(){
        return jQuery(".applicable_for :selected").val() == "agent";
    },
    cloneObject: function(object){
        return JSON.parse(JSON.parse(ItilUtil.protoJSONStringify(object)))
    },
    isNewForm: function(){
        return jQuery(".applicable_for :selected").val() == brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM;
    },
    isEditForm: function(){
        return jQuery(".applicable_for :selected").val() == brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM;
    },
    isNewSrRules: function(){
	return brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'service_request' && brUtil.srDescriptionEnabled;
    },
    filterRequesterSpecificFields: function(conditions, userType){
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER){
            conditions = _.reject(conditions, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER_USER_FIELDS.indexOf(obj.name) > -1
            });
        }
        return conditions;
    },
    filterAgentSpecificFields: function(conditions, userType){
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.AGENT){
            conditions = _.reject(conditions, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_USER_FIELDS.indexOf(obj.name) > -1
            });
        }
        return conditions;
    },
    filterAgentSpecificTicketFields: function(conditions, userType){
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.AGENT){
            conditions = _.reject(conditions, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_TICKET_FIELDS.indexOf(obj.name) > -1
            });
            conditions = _.reject(conditions, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_CHANGE_FIELDS.indexOf(obj.name) > -1
            });
        }
        return conditions;
    },
    filterUserSpecificConditions: function(permittedConditions, userType){
        var userObj = _.find(permittedConditions, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.USER});
        userObj.choices = brUtil.filterAgentSpecificFields(userObj.choices, userType);
        userObj.choices = brUtil.filterRequesterSpecificFields(userObj.choices, userType);

        var ticketObj = _.find(permittedConditions, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE});
        ticketObj.choices = brUtil.filterAgentSpecificTicketFields(ticketObj.choices, userType);
        return permittedConditions;
    },
    modifyActionFields: function(permittedActions, formType, userType){
        permittedActions = brUtil.filterUserSpecificActions(permittedActions, userType);
        permittedActions = brUtil.filterFormSpecificActions(permittedActions, formType);
        return permittedActions;
    },
    getNewActions: function(actions, filterArray) {
        return actions.map(action => {
            const choices = action.choices;
            if (choices) {
                const filteredChoices = Object.fromEntries(
                    Object.entries(choices).filter(([key]) => !filterArray.includes(key))
                );
                return Object.assign({}, action, { choices: filteredChoices });
            } else {
                return action;
            }
        });
    },
    filterUserSpecificActions: function(actions, userType){
        const actionFieldsConfig = brUtil.BUSINESS_RULE_CONSTANTS.ALLOWED_ACTION_FIELDS_CONFIGURATION; 
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.AGENT && actionFieldsConfig && actionFieldsConfig.AGENT_FIELDS){
            actions = brUtil.getNewActions(actions, actionFieldsConfig.AGENT_FIELDS);
        }
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER && actionFieldsConfig && actionFieldsConfig.REQUESTER_FIELDS) {
            actions = brUtil.getNewActions(actions, actionFieldsConfig.REQUESTER_FIELDS);
        }
        return actions;
    },
    filterFormSpecificActions: function(actions, formType) {
        const actionFieldsConfig = brUtil.BUSINESS_RULE_CONSTANTS.ALLOWED_ACTION_FIELDS_CONFIGURATION;
        if(formType != brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM && actionFieldsConfig && actionFieldsConfig.NEW_FORM_FIELDS) {
            actions = brUtil.getNewActions(actions, actionFieldsConfig.NEW_FORM_FIELDS);
        }
        if(formType != brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM && actionFieldsConfig && actionFieldsConfig.EDIT_FORM_FIELDS) {
            actions = brUtil.getNewActions(actions, actionFieldsConfig.EDIT_FORM_FIELDS);
        }
      // When feature is disabled the fields is a hashmap of name and label
      // When feature is enabled the fields is an array as shown below
      // [{label: 'item fields', fields: fieldhash}, {label: 'ticket fields', fields: ticketFieldsHash}]
      // When formtype is not 'new form',  only ticket fields must removed from fields array

      if (brUtil.isNewSrRules()) {
        var fieldHash;
        actions.forEach(function(action) {
          if (action.choices.choices) {
            action.choices.choices.forEach(function(fieldSet) {
              if(fieldSet.name === 'service_request') {
                fieldHash = fieldSet.choices
              }
            })
          } else {
            fieldHash = action.choices
          }
          action.choices = {
            choices: [{
              label: brUtil.BUSINESS_RULE_CONSTANTS.SR_ITEM_FIELDS.label,
              name: brUtil.BUSINESS_RULE_CONSTANTS.SR_ITEM_FIELDS.name,
              choices: fieldHash,
            }]
          }

          if(formType === brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM &&  !['populate', 'remove'].includes(action.name)) {
            action.choices.choices.push(brUtil.BUSINESS_RULE_CONSTANTS.SR_TICKET_FIELDS)
          }
        })
      } 
      return actions
    },
    fieldMappingPatch: function(conditionDataSource) {
        // convert email field to requester id for Ticket and Current Ticket
        [brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE, brUtil.BUSINESS_RULE_CONSTANTS.CURRENT_ENTITY].forEach(function (moduleName) {
            // Right now we have only email -> requester patching. This can be revamped as another loop, if we need more patching
            var currentFieldName = Object.keys(brUtil.BUSINESS_RULE_CONSTANTS.PATCH_FIELD_MAPPINGS)[0];
            var newFieldName = brUtil.BUSINESS_RULE_CONSTANTS.PATCH_FIELD_MAPPINGS[currentFieldName];
            var moduleObj = _.find(conditionDataSource, function (obj) {
                return obj.name == moduleName;
            });
            if (moduleObj) {
                var field = _.find(moduleObj.choices, function (obj) {
                    return obj.name == currentFieldName;
                });
                if (field) {
                    field.name = newFieldName;
                }

                //Adding fields manually as this field is specific to business rules. Can be moved to loop if we have similar handling in future
                if (brUtil.br_system_action_control_feature_enabled && brUtil.service_catalog_enabled){
                    moduleObj.choices.push(brUtil.BUSINESS_RULE_CONSTANTS.FILTER_CONDITION_PATCH);
                }
            }
        });
        return conditionDataSource;
    },
    filterFormSpecificFields: function(conditions, formType, objType){
        if(objType == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE){
            // Remove Subject, Requester ID if it is not new form. They are valid only when New Form is selected.
            if(formType != brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM) {
                conditions = _.reject(conditions, function (obj) {
                    return brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM_FIELDS.indexOf(obj.name) > -1
                });
            }
            if(formType != brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM) {
                conditions = _.reject(conditions, function (obj) {
                    return brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM_FIELDS.indexOf(obj.name) > -1
                });
            }
            if(brUtil.BUSINESS_RULE_CONSTANTS.CHANGE_PLANNING_FIELDS_NAME) {
                //Discard fields by field_type from both new & edit form.
                conditions = _.reject(conditions, function (obj) {
                    return brUtil.BUSINESS_RULE_CONSTANTS.CHANGE_PLANNING_FIELDS_NAME.indexOf(obj.field_type) > -1
                });
            }
        } else if(objType == brUtil.BUSINESS_RULE_CONSTANTS.CURRENT_ENTITY){
            // Remove Description if current entity is selected.
            conditions = _.reject(conditions, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.CURRENT_ENTITY_FIELDS.indexOf(obj.name) > -1
            });
        }
        return conditions;
    },
    filterFormSpecificConditions: function(permittedConditions, formType){
        var ticketObj = _.find(permittedConditions, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE});
        ticketObj.choices = brUtil.filterFormSpecificFields(ticketObj.choices, formType, brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE);
        var currTicketObj = _.find(permittedConditions, function(obj){ return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.CURRENT_ENTITY});
        if(currTicketObj && currTicketObj.choices){
            currTicketObj.choices = brUtil.filterFormSpecificFields(currTicketObj.choices, formType, brUtil.BUSINESS_RULE_CONSTANTS.CURRENT_ENTITY);
        }
        return permittedConditions;
    },
    sanitizeConditions: function(permittedConditions, formType, userType){
        // Strip fields with ignore_condition from every module. Eg: RTE in SR, resolution notes in ticket
        permittedConditions.forEach(function(moduleObj) {
            if (moduleObj && moduleObj.choices) {
                moduleObj.choices = _.reject(moduleObj.choices, function(obj) { return obj.ignore_condition; });
            }
        });

        // Remove Role and Group for Requesters
        permittedConditions = brUtil.filterUserSpecificConditions(permittedConditions, userType);
        // Remove Description for all options. Description is not supported in conditions.
        // Remove Ticket Type for New Form; Subject, Requester for Edit Form.
        permittedConditions = brUtil.filterFormSpecificConditions(permittedConditions, formType);

        moveFormBrUtil.filterConditions(permittedConditions);
        return permittedConditions;
    },
    sanitizeSavedConditions: function(savedCond, formType, userType){
        if(formType != brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM) {
            savedCond = _.reject(savedCond, function(obj){
                return brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
            });
        }
        if(formType != brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM) {
            savedCond = _.reject(savedCond, function(obj){
                return brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
            });
        }
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.AGENT){
            savedCond = _.reject(savedCond, function(obj){
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_USER_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.USER;
            });

            savedCond = _.reject(savedCond, function(obj){
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_TICKET_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE;
            });

            savedCond = _.reject(savedCond, function (obj){
                return brUtil.BUSINESS_RULE_CONSTANTS.AGENT_CHANGE_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE
            });
        }
        if(userType != brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER){
            savedCond = _.reject(savedCond, function (obj) {
                return brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER_USER_FIELDS.indexOf(obj.name) > -1 && obj.parent_name == brUtil.BUSINESS_RULE_CONSTANTS.USER;
            });
        }
        return savedCond;
    },

    changeFieldType: function(conditions) {	
      /**	
       * Change field type of planning section fields and maintenance-window to no_value - change business rule
       */	
      _.each(conditions, function(category){ 
        if((category.name === 'change' || category.name === 'current_entity') && category.choices) {
          category.choices.forEach(function(condition) {	
            if(condition.type === 'Itil::ChangeAnalysisField' || condition.field_type === 'default_change_window') {	
                condition.field_type = 'no_value';	
            }	
          });	
        }
      })
      return conditions;	
    },
    /**
     * Generic function to disable/enable select options
     * @param {domElement} targetElm
     * @param {Array} optionsToDisable
     * @param {Boolean} isDisabled
     */
    disableSelectOption: function (targetElm, optionsToDisable, isDisabled) {
        var $this = jQuery(targetElm);
        optionsToDisable = optionsToDisable || [];
        $this.find('option').each(function() {
          if(optionsToDisable.indexOf(jQuery(this).val()) > -1) {
            jQuery(this).prop("disabled", isDisabled);
          }
        });
    },

    constructMetaData: function(lookupFields, type){
        var metaData = {};
        if (type === "action") {
            var filterNode = jQuery('#businessrule_action');
            var custom_lookups = Object.keys(lookupFields || {});
            custom_lookups.push('department_id');
            custom_lookups.forEach( function (field_name){
            var action = filterNode.find(".filter-selected[value='" + field_name + "']").parent().find("[data-type='name']");
            if (action && (action.attr('value') === 'populate' || action.attr('value') === 'remove')) {
                popup_element = filterNode.find(".filter-selected[value='" + field_name + "']").parent().next(".popup-widget");
                metaData[field_name] = {};
                popup_element.find(".selected-list input[type='checkbox']").each(function () {
                    if (this.name !== 'select-all') {
                        metaData[field_name][this.name] = jQuery(this).next('span.content').text();
                    }
                });
            }});
        } else if (type === "condition") {
            var filterNode = jQuery('#businessrule_filter');
            var custom_lookups = Object.keys(lookupFields || {});
            var searchable_fields = custom_lookups.concat(brUtil.BUSINESS_RULE_CONSTANTS.SEARCHABLE_FIELDS);
            searchable_fields.forEach( function (field_name){
                filterNode.find(".filter-selected[value='" + field_name + "']").parent().find("[data-type='value']").find('span').each(function () {
                    var rowMetaJSON = {};
                    var id = jQuery(this).parent().find('[name="value"]').val();
                    var value = jQuery(this).text();
                    rowMetaJSON[id] = value;
                    metaData[field_name] = jQuery.extend(metaData[field_name], rowMetaJSON)
                });
            });
        }
        return metaData;
    },
    getValidationErrorMessage: function(){
        // XSS security fix - to avoid javascript injections.
        var errorMessage = jQuery('#validate-error').val();
        return unescapeHtml(DOMPurify.sanitize(errorMessage, {ALLOWED_TAGS: []}));
    },

    /**
     * Finds a field object by fieldName and moduleName from the data source
     * @param {String} fieldName - The field name (e.g., "date_formula_500013")
     * @param {String} moduleName - The module/multilevel_key (e.g., "service_request")
     * @param {Array} dataSource - Source data containing field definitions
     * @returns {Object|null} - The field object if found, null otherwise
     */
    findFieldObj: function(fieldName, moduleName, dataSource) {
        if (!fieldName || !moduleName || !dataSource) {
            return null;
        }

        var moduleObj = _.find(dataSource, function(obj) {
            return obj.name === moduleName;
        });

        if (moduleObj && moduleObj.choices) {
            return _.find(moduleObj.choices, function(obj) {
                return obj.name === fieldName;
            }) || null;
        }

        return null;
    },

    /**
     * Checks if a specific field is a formula field by looking it up in the source data
     * @param {String} fieldName - The field name (e.g., "date_formula_500013")
     * @param {String} moduleName - The module/multilevel_key (e.g., "service_request")
     * @param {Array} conditionDataSource - Source data containing field definitions
     * @returns {Boolean} - True if the field has formula=true
     */
    isFormulaField: function(fieldName, moduleName, conditionDataSource) {
        var fieldObj = this.findFieldObj(fieldName, moduleName, conditionDataSource);
        return fieldObj && fieldObj.formula === true;
    },

    /**
     * Checks if any formula field exists in the given condition data
     * @param {Array} conditionData - Array of condition objects from the filter widget
     * @param {Array} conditionDataSource - Source data containing field definitions
     * @returns {Boolean} - True if at least one formula field exists in conditions
     */
    hasFormulaFieldInConditions: function(conditionData, conditionDataSource) {
        if (!conditionData || !conditionData.length) {
            return false;
        }

        for (var i = 0; i < conditionData.length; i++) {
            var condition = conditionData[i];
            var moduleName = condition.parent_name || condition.multilevel_key;
            if (moduleName && condition.name && conditionDataSource) {
                if (brUtil.isFormulaField(condition.name, moduleName, conditionDataSource)) {
                    return true;
                }
            }
        }

        return false;
    },

    /**
     * Updates the action radio buttons based on whether formula fields exist in conditions
     * If formula field exists: disable "Perform an action" and auto-select "Validate form on submission"
     * @param {Boolean} hasFormulaField - Whether formula field exists in conditions
     */
    updateActionRadioForFormulaField: function(hasFormulaField) {
        var performActionRadio = jQuery("#perform_action_radio");
        var validateRadio = jQuery("#validate_radio");
        var performActionLabel = performActionRadio.parent();
        var tooltipMsg = I18n.t('js_translations.business_rules.perform_action_disabled_formula_tooltip');

        if (hasFormulaField) {
            // Auto-select "Validate form on submission" and trigger change to handle show/hide
            validateRadio.prop('checked', true).trigger('change');
        }
        // Disable/Enable 'Perform an action' radio button
        performActionRadio.prop('disabled', hasFormulaField);
        performActionLabel.toggleClass('disabled', hasFormulaField);

        if (hasFormulaField) {
            performActionLabel.attr({ title: tooltipMsg, 'data-force-placement': 'top-start' }).addClass('tooltip');
        } else {
            performActionLabel.removeClass('tooltip').removeAttr('data-original-title').removeAttr('data-force-placement');
        }
    },

    /**
     * Checks if there are any actions configured in the action widget
     * @returns {Boolean} - True if actions are configured
     */
    hasConfiguredActions: function() {
        var actionRows = jQuery('#businessrule_action .filter-row');
        return actionRows.length > 0;
    },

    /**
     * Clears all configured actions from the action widget
     */
    clearActionWidget: function() {
        // Remove all filter rows from the action widget
        jQuery('#businessrule_action .filter-row').remove();
        // Show the "no actions" placeholder if it exists
        jQuery('.no-actions-image').show();
    },

    /**
     * Generic confirmation modal wrapper with sensible defaults for business rules.
     * @param {Object} options - Modal configuration options
     * @param {String} [options.title] - Modal title (default: warning_title)
     * @param {String} [options.content] - Modal content (default: warning_content)
     * @param {String} [options.submitLabel] - Submit button label (default: 'Proceed')
     * @param {String} [options.width] - Modal width (default: '500px')
     * @param {String} [options.classes] - CSS classes (default: 'auto-height modal-medium')
     * @param {Function} [options.onConfirm] - Callback when user confirms
     * @param {Function} [options.onCancel] - Callback when user cancels
     */
    showConfirmationModal: function(options) {
        var defaults = {
            title: I18n.t('js_translations.business_rules.warning_title'),
            content: I18n.t('js_translations.business_rules.warning_content'),
            submitLabel: I18n.t('js_translations.proceed'),
            width: '500px',
            classes: 'auto-height modal-medium',
            onConfirm: null,
            onCancel: null
        };
        var settings = Object.assign({}, defaults, options);

        ItilUtil.createConfirmModal({
            width: settings.width,
            classes: settings.classes,
            title: settings.title,
            content: "<p>" + settings.content + "</p>",
            submit_label: settings.submitLabel,
            confirmCallback: settings.onConfirm,
            cancelCallback: settings.onCancel
        });
    },

    businessRuleUrl: function (currentWorkspaceId, brConstants, endpoint) {
        var baseUrl = API_V2_PATH;
        var urlPath;
        endpoint = endpoint || '';

        if (brConstants.USE_ITIL_URL) {
            // itil-business-rule/ws/1/problem/configs
            urlPath = brConstants.ITIL_BR_BASE_URL + ESM_UTILS.url_generator(currentWorkspaceId, '/' + brConstants.BR_TYPE + brConstants.COLLECTION_URL);
        } else {
            // ws/1/change_business_rules
            urlPath = ESM_UTILS.url_generator(currentWorkspaceId, brConstants.COLLECTION_URL);
        }

        return baseUrl + urlPath + endpoint;
    }
};

// To scroll and highlight newly created active rule
window.highlightRule = function (brListContainer) {
    var ruleId = ItilUtil.sessionStorage.get('br-highlight-id');
    var ruleNode = jQuery("#br-" + ruleId);
    if (ruleNode.length) {
        if (jQuery(brListContainer + " .br_item").length > 8) {
            var rulesContainer = document.getElementById("br-container");
            rulesContainer.scrollTop = rulesContainer.scrollHeight
        }
        // Highlight row
        ruleNode.addClass('record_highlight');
        ItilUtil.sessionStorage.remove('br-highlight-id');
    }
};

// Scroll to an element in page
window.scrollToNode = function (element) {
    jQuery('html, body').animate({scrollTop: element.offset().top - 50}, 800);
};

/**
 * Class to maintain Business Rules states and responsible for everything at New/Edit/List pages.
 * This executes in following sequence:
 * <ul> <li> Initialize state variables </li> <li> Display Toasters (if any) </li> <li> Load Page (hbs template) </li> <li> Assigns submit function </li> <li> Attach Events, and also has</li>
 * <li> Methods to submit/validate form</li>
 * <p>Try to use the brUtil as much as possible, for helper/utility methods.</p>
 * @param {String} pageType The page type. Can be New/Edit or List.
 * @param {Object} ruleData Business Rule DB record. Applicable only for Edit page.
 * @param {Array} fieldData Ticket Fields, Current Ticket Fields and User Fields. Used by filter component. Applicable only for New/Edit page.
 */
 window.BusinessRuleConfig = function(pageType, ruleData, fieldData, metaData, brRuleConstants) {
    // rule name xss handling
    if (ruleData && ruleData.name) {
        ruleData.name = DOMPurify.sanitize(ruleData.name);
    }

    // member variables
    this.pageType = pageType;
    this.submitFn = null;
    this.ruleData = ruleData || {}; // used as count in list pages
    this.metaData = metaData || {};
    this.BUSINESS_RULE_CONSTANTS = brRuleConstants || {};
    this.formType = this.BUSINESS_RULE_CONSTANTS.NEW_FORM;
    this.userType = this.BUSINESS_RULE_CONSTANTS.AGENT;

    //loading the approval status meta data
    if(brUtil.br_system_action_control_feature_enabled && this.BUSINESS_RULE_CONSTANTS.FILTER_CONDITION_PATCH){
        for(var status in this.metaData.approval_status){
            if(this.metaData.approval_status[status] != ""){
                this.BUSINESS_RULE_CONSTANTS.FILTER_CONDITION_PATCH.choices[status] = this.metaData.approval_status[status];
            }
        }
    }

    if(pageType != this.BUSINESS_RULE_CONSTANTS.LIST){
        brUtil.metaData = this.metaData;
        this.conditionDataSource = brUtil.fieldMappingPatch(fieldData); // Condition Source Data
        this.actionDataSource = brUtil.fillActionData(fieldData); // Fill action source Data
        this.lookupFields = brUtil.getLookupFields(fieldData);
        this.fieldsOptions = brUtil.getLookupFieldsOptions(fieldData);
        this.datePlaceholders = brUtil.getDatePlaceholders(fieldData);
    }

    this.attachEvents = function() {
        // Event for Action - Validation Radio Button
        jQuery('#action_choicelist').on('change', function() {
            if(jQuery("#perform_action_radio").is(':checked')){
                jQuery('#businessrule_action').show();
                jQuery('#businessrule_validation').hide();
            }
            else{
                jQuery('#businessrule_action').hide();
                jQuery('#businessrule_validation').show();
            }
        });

        // Events for information icons

        jQuery(document).on('click','#test-error', function(e) {
            var testMsg = DOMPurify.sanitize(brUtil.getValidationErrorMessage());
            if(testMsg.length > 0) {
                toastr.clear();
                toastr.error(testMsg);
            }
        });

        jQuery(document).on('click','#add-desc', function(e) {
            jQuery('#br-desc').show();
            jQuery('#add-desc').hide();
        });

        jQuery('#save_only, #br_save_and_activate').on('click', jQuery.proxy(function(e) {
            this.submitValidate(e);
        },this));
         jQuery(document).on('click','.br_save',  jQuery.proxy(function() {
            this.brActivate();
        },this));

        jQuery(document).on('click','#advanced-link', function(e) {
            jQuery('#adv-settings').toggle();
            jQuery('.collapse-arrow').toggleClass('ficon-arrow-right');
        });

        jQuery(document).on('click', '#businessrule_filter_btn', function(e){
            jQuery('#condition_error .fs-banner').remove();
        });

        jQuery(document).on('click', '#businessrule_action_btn', function (e) {
            jQuery('.br_no_rules .fs-banner').remove();
            jQuery(".no-actions-image").hide();
        });

        jQuery(document).on('input', '#validate-error', function (e) {
            jQuery('.br_no_rules .fs-banner').remove();
        });

        jQuery(document).on('input propertychange', '#validate-error', function (e) {
            jQuery('#test-error')[this.value ? "removeClass" : "addClass"]("hidden");
        });
        
        //Hide maintencnce window field when action is set_option
        if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change') {
            jQuery('#businessrule_action').on('focus', '.filter-autosuggest', function (e) {
                var value = jQuery(e.target).parents('.filter').find('[data-type="name"]').attr('value');
                if(value == 'populate' || value == 'remove') {
                    jQuery(e.target).parent().find('.filter-dropdown').find('li[name="change_window_id"]').hide();
                }
            });
        }
    };

    this.attachListPageEvents = function(){
        if(this.ruleData.count < 1 ){
            jQuery(document).on('click','#create_tkt_br', function() {
                window.location.href = API_V2_PATH + ESM_UTILS.url_generator(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS.NEWPAGE_URL);
            });
        }
        var attachCatalogItems = function (url, id, search_key) {
            var data_hash = { workspace_id: this.metaData.current_workspace_id };
            jQuery.ajax({
                url: url,
                type: "GET",
                dataType: 'json',
                data: data_hash,
                success: function (data) {
                    var items = data.items;
                    var modal_body = jQuery("#create_sr_rules").find(".modal-body");
                    if (search_key === undefined) {
                        var items_template = HBSUtils.getTemplate('business_rule/sr_modal_body')({ categories: categories, selected_category: categories[id], seleted_id: id });
                        modal_body.find(".category-list-wrapper").remove();
                        modal_body.find(".sloading").hide();
                        modal_body.html(items_template);
                    }
                    var items_list = HBSUtils.getTemplate('business_rule/sr_items_list')({ items: items });
                    modal_body.find(".sr_items_wrapper").html(items_list);
                    if (items.length === 0) {
                        var trimmedSearch = (search_key || '').trim();
                        var emptyListMessage = trimmedSearch
                            ? I18n.t('js_translations.business_rules.no_items_available', { text: _.escape(trimmedSearch) })
                            : I18n.t('js_translations.business_rules.no_items_in_service_category');
                        modal_body.find(".list-noinfo span.small").html(emptyListMessage);
                    } else {
                        var module_list = jQuery(".sr_items_wrapper");
                        module_list.pageless({
                            url: url,
                            currentPage: 1,
                            distance: 300,
                            dataType: "json",
                            complete: function (res) {
                                var li = "";
                                res.items.each(function (item_obj) {
                                    li += " <tr><td class='radio'><input class='selector' class='valid' name='itil_item_id' type='radio'value=" + item_obj.id +
                                        "/></td><td class='name'>" + item_obj.name + "</td></tr>";
                                })
                                jQuery(".link_module_table #result_set").append(li);
                            }
                        });
                    }
                },
            });
        }
        var getCatalogItems = function (url, id, search_key) {
            jQuery.ajax({
                url: "/catalog/categories",
                type: "GET",
                dataType: 'json',
                success: function (data) {
                    categories = {};
                    data.each(function (category) {
                        categories[category.id] = category.name;
                    });
                    categories[-1] = I18n.t('js_translations.business_rules.all_service_item');
                },
                complete: function(){
                    attachCatalogItems(url, id, search_key, categories);
                }
            });
        }
        jQuery(document).on("click", "#new_sr_rules", function () {
            getCatalogItems("/catalog/items/fetch_catalog_items", -1);
        });
        jQuery(document).on("click", "#category-dropdown #select_filter .item-selection", function () {
            var id = jQuery(this).attr('value');
            var url = "/catalog/items/fetch_catalog_items?category_id=" + id;
            if (id == -1) {
                url = "/catalog/items/fetch_catalog_items";
            }
            getCatalogItems(url, id);
        });
        jQuery(document).on("input", "#module_list #search_module", _.debounce(function () {
            var input = jQuery(this),
                search_key = input.val();
            category_id = parseInt(jQuery('#category-dropdown #category_title').attr('data-id'));
            var url = "/catalog/items/fetch_catalog_items?search_term=" + search_key;
            if (category_id !== -1) {
                url += "&category_id=" + category_id;
            }
            getCatalogItems(url, category_id, search_key);
        }
        ));
        jQuery(document).on("click", "#sr-item-dd #select_filter .item-selection", function () {
              var input = jQuery(this),
                  search_key = input.html(),
                  sr_br_list_id = '#local_service_request_br_list',
                  module_list = input.closest("#service_request_rules").find(sr_br_list_id);
                  jQuery("#catalog_item_title").html(search_key);
                  jQuery("#catalog_item_title").append("<span class='ficon-caret-down'</span>");
              if (input.attr("value") !== "-1") {
                  jQuery("#service_request_br_reorder_button").removeClass('disabled');
                  var elem = module_list.find("tr:not('.br_header')").filter(function () {
                      return search_key.trim() === jQuery(this).find('td.br-catalog-name').html().trim();
                  });
                  module_list.find("tr:not('.br_header')").hide();
                  if (elem.length > 0) {
                      elem.show();
                      var elem_ids = [];
                      elem.each(function() {elem_ids.push(jQuery(this).attr('id'))});
                      var reorder_list = jQuery("#service_request_business_rules_sort").find(".ui-sortable li");
                      reorder_list.hide();
                      reorder_list.each(function(){
                        var item_id = jQuery(this).attr('item_id');
                        if(_.include(elem_ids,"br-"+item_id)){
                          jQuery(this).show();
                        }
                      });
                  }
              }else{
                jQuery("#service_request_br_reorder_button").addClass('disabled');
                module_list.find("tr:not('.br_header')").show();
              }
          }
        );
        jQuery(document).on("click", '#result_set tr', function() {
            jQuery(this).find('td input:radio').prop('checked', true);
        });
        jQuery(document).on("click","#create_sr_rules-submit", function (event) {
            event.preventDefault();
            var selected_item = jQuery("#create_sr_rules").find("input[name=itil_item_id]:checked");
            if(selected_item.length){
              item_id = parseInt(selected_item.attr("value"));
              window.location.href = ESM_UTILS.url_generator(window.metaData.current_workspace_id, '/admin/service_request_business_rules/new?item_id='+item_id);
            }else{
              jQuery("#create_sr_rules").find("#error_dom").show();
            }
        });
        jQuery(document).on("click", "#category_title", function (){
            jQuery("#category-dropdown").find(".dropdown-menu").toggleClass("hide");
        });

        // Task business rule module selection
        jQuery(document).off('click', '#task_business_rule_select').on('click', '#task_business_rule_select', function (event) {
            event.preventDefault();

            var $this = jQuery(this);
            var taskModules = [
                { value: 'ticket_task', url: $this.data('ticket-task-url'), label: I18n.t('js_translations.business_rules.ticket_task') }
            ];
            if ($this.data('change-problem-task-br-enabled')) {
                taskModules.push(
                    { value: 'change_task', url: $this.data('change-task-url'), label: I18n.t('js_translations.business_rules.change_task') },
                    { value: 'problem_task', url: $this.data('problem-task-url'), label: I18n.t('js_translations.business_rules.problem_task') }
                );
            }
            var modalBodyHtml = HBSUtils.getTemplate('business_rule/task_select_modal')({ taskModules });

            var templateOptions = {
                modalId: 'task_module_select_modal',
                title: I18n.t('js_translations.business_rules.select_module'),
                submitLabel: I18n.t('js_translations.proceed'),
                styleClass: 'itil_new_dialog modal-small',
                modalBodyContent: modalBodyHtml,
                onCancel: function (modalContext) {
                    modalContext.toggleVisibility(false);
                },
                onConfirm: function (modalContext) {
                    var selectedModule = jQuery('#task_module_dropdown option:selected');
                    modalContext.toggleVisibility(false);
                    window.location.href = selectedModule.data('url');
                }
            };

            var taskSelectModal = new ModalDialogHelper(templateOptions);
            taskSelectModal.setConfirmButtonDisableState(true);

            // Enable/disable proceed button based on selection
            jQuery('#task_module_dropdown').on('change', function () {
                var hasSelection = jQuery(this).val() !== '';
                taskSelectModal.setConfirmButtonDisableState(!hasSelection);
            });

            taskSelectModal.toggleVisibility(true);
        });
    };

    // controller
    this.loadPage = function () {
        switch (this.pageType) {
            case this.BUSINESS_RULE_CONSTANTS.NEW:
                this.paintNewPage();
                this.submitFn = this.createFn;
                this.attachEvents();
                break;
            case this.BUSINESS_RULE_CONSTANTS.CLONE:
                this.paintEditPage();
                this.submitFn = this.createFn;
                this.attachEvents();
                break;
            case this.BUSINESS_RULE_CONSTANTS.EDIT:
                this.paintEditPage();
                this.submitFn = this.updateFn;
                this.attachEvents();
                break;
            case this.BUSINESS_RULE_CONSTANTS.LIST:
                this.displayToastersOnLoad();
                this.loadFn();
                this.attachListPageEvents();
                break;
        }
    };


    // Renders condition widget with / without saved data.
    this.renderConditionWidget = function(data, savedData) {
        var permittedConditions = _.filter(brUtil.cloneObject(this.conditionDataSource), function(obj){ return data.modules.indexOf(obj.name) > -1 });
        permittedConditions = brUtil.sanitizeConditions(permittedConditions, this.formType, this.userType);
        savedData = brUtil.sanitizeSavedConditions(savedData, this.formType, this.userType);
        var placeholdersClone = this.datePlaceholders;
        if(this.formType !== brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM){
            placeholdersClone = _.reject(placeholdersClone, function(obj){return obj.name == "current_entity"});
        }
        if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change') {
            permittedConditions = brUtil.changeFieldType(permittedConditions);
        }
        this.metaData.lookupFields = this.lookupFields;
        this.metaData.lookupFieldsOptions = this.fieldsOptions;
        var custom_lookups = Object.keys(this.lookupFields || {});
        var searchable_fields = custom_lookups;
        strategyUtils.requireStrategy('searchable_fields', (strategy_based_searchable_fields) => {
            searchable_fields = searchable_fields.concat(strategy_based_searchable_fields)
        }, {
            SEARCHABLE_FIELDS: this.BUSINESS_RULE_CONSTANTS.SEARCHABLE_FIELDS,
            BR_TYPE: this.BUSINESS_RULE_CONSTANTS.BR_TYPE,
         });
        this.metaData = Object.assign({},this.metaData,brUtil.constructMetaData(this.lookupFields,"condition"));
        jQuery('#businessrule_filter').replaceWith('<div id="businessrule_filter"></div>');

        var d42Data = d42BusinessRulesUtil.extractD42RecordsFromConditions(savedData, this.metaData.lookupFieldsOptions);
        var d42Records = d42Data.d42Records;
        var hasD42Records = d42Data.hasD42Records;

        var metaData = Object.assign({},this.metaData);
        var context = {
            current_workspace_id: metaData.current_workspace_id,
        };

        d42BusinessRulesUtil.processLookupValues(d42Records, hasD42Records, metaData).then(() => {
            strategyUtils.requireStrategy(['search_urls', 'br_condition_filter'], (search_urls, br_condition_filter) => {
                jQuery('#businessrule_filter').conditionFilter({
                    'ignore_field_types': ['subject'],
                    'fieldsJSON': permittedConditions,
                    'no_value_ops_list': ['is_empty', 'is_not_empty'],
                    'add_new_label': I18n.t('js_translations.business_rules.add_condition'),
                    'ops_list' : this.BUSINESS_RULE_CONSTANTS.CONDITION_OPERATORS,
                    'set_data': savedData,
                    "searchable_fields": searchable_fields,
                    "date_placeholders": placeholdersClone,
                    'search_urls': search_urls,
                    'meta_data': metaData || [],
                    'lookup_fields': this.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES,
                    'constructOptionsWithModuleInfo': br_condition_filter.constructOptionsWithModuleInfo,
                    'getModuleStatusAndName': br_condition_filter.getModuleStatusAndName,
                    'generateCustomLabelForSavedConditions': br_condition_filter.generateCustomLabelForSavedConditions,
                    'isMspModule': br_condition_filter.isMspModule,
                    'showFullTextForSelectedPill': br_condition_filter.showFullTextForSelectedPill,
                    'allowEmptyRhs': br_condition_filter.allowEmptyRhs,
                    'useMspSearch': br_condition_filter.useMspSearch,
                    'useMspSearchableFields': br_condition_filter.useMspSearchableFields,
                });
            }, context);
        })
    
        var self = this;

        // Listen to filter component events to detect formula fields and update action radio buttons
        // cf.change - triggered when a filter item is created/changed
        // cf.remove - triggered when a filter row is removed
        jQuery('#businessrule_filter').off('cf.change cf.remove').on('cf.change cf.remove', function(e, data) {
            // Check if this is a field name selection (not operator/value change)
            var isFieldNameChange = e.namespace === 'change' && data && data.type === 'name' && data.name && data.multilevel_key;
            
            // Handle formula field selection specially
            if (isFieldNameChange) {
                var isFormulaField = brUtil.isFormulaField(data.name, data.multilevel_key, self.conditionDataSource);
                if (isFormulaField) {
                    // Check if there are already actions configured
                    var hasActions = brUtil.hasConfiguredActions();
                    var isPerformActionSelected = jQuery("#perform_action_radio").is(':checked');
                    
                    if (hasActions && isPerformActionSelected) {
                        // Store field info for use in cancel callback
                        var formulaFieldName = data.name;
                        var formulaMultilevelKey = data.multilevel_key;
                        
                        // Show confirmation modal since actions will be cleared
                        brUtil.showConfirmationModal({
                            title: I18n.t('js_translations.business_rules.formula_field_conflict_title'),
                            content: I18n.t('js_translations.business_rules.formula_field_conflict_content'),
                            submitLabel: I18n.t('js_translations.business_rules.formula_field_conflict_submit'),
                            onConfirm: function() {
                                // User confirmed - clear actions and switch to validation mode
                                brUtil.clearActionWidget();
                                brUtil.updateActionRadioForFormulaField(true);
                            },
                            onCancel: function() {
                                var $fieldElement = jQuery('#businessrule_filter')
                                    .find('div.filter-selected[value="' + formulaFieldName + '"][multilevel_key="' + formulaMultilevelKey + '"]');
                                var $row = $fieldElement.closest('.filter-row');
                                if ($row.length) {
                                    $row.find('.filter-selected').remove();
                                }
                            }
                        });
                    } else {
                        // No actions configured or already in validation mode - just update radio
                        brUtil.updateActionRadioForFormulaField(true);
                    }
                    return;
                }
            }
            
            // For non-formula field selection or row removal, check if any formula fields remain
            if (isFieldNameChange || e.namespace === 'remove') {
                // Re-enable action radio if no formula fields remain in conditions
                // Uses setTimeout to allow DOM to update first
                setTimeout(function() {
                    if (!self.hasFormulaFieldInConditionsDOM()) {
                        brUtil.updateActionRadioForFormulaField(false);
                    }
                }, 0);
            }
        });
     };

     this.submitValidate = function(e) {
         e.preventDefault();
         e.stopPropagation();
        var self = this;
        var hasTicket = false;
        var conditionData  = self.getConditionData();
        var hasError = false;
        var conditionArray = [];
        conditionData.each(function(condition) {
            if (condition.parent_name == self.BUSINESS_RULE_CONSTANTS.BR_TYPE){
                hasTicket = true;
                conditionArray.push(condition.name);
            }else if(self.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'service_request' && (condition.parent_name === 'requester' || condition.parent_name === 'requested_for')){
                hasTicket = true;
                conditionArray.push(condition.name);
            }
        });
        var actionData = self.getActionData();
        var conditionComponentDiv = jQuery('#businessrule_filter');
        var actionComponentDiv = jQuery('#businessrule_action');

        //restricting system actions in support portal
        var applicableFor = jQuery(".applicable_for :selected").val();
        if(brUtil.br_system_action_control_feature_enabled && brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS && (applicableFor == 'requester' || applicableFor == 'both')){
            actionData['action'].each(function(action){
                var filter = actionComponentDiv.find('div[value='+action['property']+']').parent();
                brUtil.BUSINESS_RULE_CONSTANTS.BR_SYSTEM_ACTIONS.each(function(sysAction){
                    if(_.include(brUtil.BUSINESS_RULE_CONSTANTS.SUPPORT_BR_SYSTEM_ACTIONS, sysAction)) return false;
                    if(_.include(action.name, sysAction)){
                        hasError = true;
                        brUtil.renderErrorMessage(
                            filter,
                            I18n.t('js_translations.business_rules.validation_error.support_system_action')
                        );
                        return false;
                    }
                });
            });
        }
        const formType = this.getFormType();
        if (brUtil.isMoveWorkspaceEnabled() && formType !== brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM) {
            actionData['action'].forEach(action => {
                const newFormField = brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM_ONLY_SUPPORTED_FIELDS.find(field => action.name.includes(field));
                if (!newFormField) return;
                hasError = true;
                const applicableForTranslation = I18n.t("js_translations.business_rules.applicable_for." + applicableFor);
                brUtil.renderErrorMessage(
                    actionComponentDiv.find(`div[value=${newFormField}]`).parent(),
                    I18n.t('js_translations.business_rules.validation_error.ticket.' + newFormField, {
                        action: I18n.t('js_translations.business_rules.action_type.' + action.property),
                        applicable_for: applicableForTranslation,
                        form_type: I18n.t("js_translations.business_rules.applies_for." + formType)
                    })
                );
            });
        }
        hasError = moveFormBrUtil.validate({actionData, actionComponentDiv, applicableFor, formType, hasError, conditionData, conditionComponentDiv, conditionArray});
        conditionArray.each(function(prop) {
            var inAction = false;
            var filter = actionComponentDiv.find('div[value='+prop+']').parent();
            if(filter.length > 0) {
                inAction = true;
                hasError = true;
                brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.' + self.BUSINESS_RULE_CONSTANTS.BR_TYPE + '_both_action_and_condition'));
            }
            var filter = conditionComponentDiv.find('div[value='+prop+'][multilevel_key='+self.BUSINESS_RULE_CONSTANTS.BR_TYPE+']').parent();
            if(filter.length > 0 && inAction) {
                hasError = true;
                brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.' + self.BUSINESS_RULE_CONSTANTS.BR_TYPE + '_both_action_and_condition'));
            }
        });
        if(brUtil.isBackendRule()){
            ['show','hide'].each(function(act) {
                var filter = actionComponentDiv.find('div[value='+act+']').parent();
                if(filter.length > 0) {
                    hasError = true;
                    brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.backend_action'));
                }
            });
            if(hasTicket){
                 ['enable','disable'].each(function(act) {
                    var filter = actionComponentDiv.find('div[value='+act+']').parent();
                    if(filter.length > 0) {
                        hasError = true;
                        brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.' + self.BUSINESS_RULE_CONSTANTS.BR_TYPE + '_action'));
                    }
                });
            }
        }
        if(e.target.id == "br_save_and_activate") {
             jQuery("#br_state").val("active"); 
        }

        if(jQuery("#br_state").val() != "active") {
            jQuery("#br_state").val("inactive");
        }
         // if any error exists out of filter component, do not allow form to get submitted.
         if(jQuery('.filter-error').length > 0){
             return false;
         }


         if (brUtil.isValidationRule()){
             if(brUtil.getValidationErrorMessage().trim().length <= 0){
                 jQuery('.br_no_rules').fsBanner({
                     content: I18n.t('js_translations.business_rules.validation_error.no_actions'),
                     canClose: false,
                     type: 'error',
                     multiple: false
                 });
                 hasError = true;
                 scrollToNode(jQuery('.fs-banner'));
             }
         } else{
             if (actionData["action"].length <= 0){
                 jQuery('.br_no_rules').fsBanner({
                     content: I18n.t('js_translations.business_rules.validation_error.no_actions'),
                     canClose: false,
                     type: 'error',
                     multiple: false
                 });
                 hasError = true;
                 scrollToNode(jQuery('.fs-banner'));
             }
         }

         if(!hasError || jQuery('#rule-name').val().trim().length <= 0) {
            jQuery("#br_form").submit();
         }
    };

        this.brActivate = function() {
            jQuery("#br_save_and_activate").parent().addClass("disabled");
            if((!brUtil.isValidationRule() && this.getActionData()["action"].length > 0) || (brUtil.isValidationRule() && brUtil.getValidationErrorMessage().trim().length > 0)) {
                jQuery("#br_save_and_activate").parent().removeClass("disabled");
            }
        }

    // Renders action widget with / without saved data.
     this.renderActionWidget = function(data, savedData){
         var formattedData = [];
         savedData.each(function (condition) {
             var formattedCondition
             if(condition.property !== 'message'){
             if (condition.property == 'populate' || condition.property == 'remove') {
                formattedCondition = {
                     'name': condition.property,
                     'value': condition.name,
                     'operator': 'from',
                     'values': condition.values
                }
             } else {
                formattedCondition = {
                  'name': condition.property,
                  'value': condition.name
                };
             }

             if(brUtil.isNewSrRules()) {
                formattedCondition.parent_value = condition.parent_value || 'service_request';
             }
             formattedData.push(formattedCondition);
            }
         });
         // permit only applicable actions
         var permittedActions = _.filter(this.actionDataSource, function(obj){ return data.action_data.indexOf(obj.name) > -1 });
         permittedActions = brUtil.modifyActionFields(permittedActions, this.formType, this.userType);
         this.metaData.lookupFields = this.lookupFields;
        this.metaData = Object.assign({},this.metaData,brUtil.constructMetaData(this.lookupFields,"action"));
          jQuery('#businessrule_action').replaceWith('<div id="businessrule_action"></div>');

        var d42Data = d42BusinessRulesUtil.extractD42RecordsFromActions(formattedData, this.metaData.lookupFieldsOptions);
        var d42Records = d42Data.d42Records;
        var hasD42Records = d42Data.hasD42Records;

        var metaData = Object.assign({},this.metaData);
        
        d42BusinessRulesUtil.processLookupValues(d42Records, hasD42Records, metaData).then(() => {
            jQuery('#businessrule_action').conditionFilter({
              'fieldsJSON': permittedActions,
              "date_placeholders": this.datePlaceholders,
              'field_type': 'no_operator_multiselect',
              'set_data': formattedData,
              'add_new_label': I18n.t('js_translations.business_rules.add_action'),
              'meta_data': metaData || [],
              'lookup_fields': this.BUSINESS_RULE_CONSTANTS.LOOKUP_FIELD_TYPES,
              'page_name': 'business_rules',
              'hasMultiLevelValArray': brUtil.isNewSrRules()
          });
        });

         if(this.ruleData.is_validation && brUtil.isValidationRule()){
             jQuery('#businessrule_action').hide();
         }
         if (savedData.length) {
             jQuery(".no-actions-image").hide();
         }
     };
    this.paintNewPage = function () {
         // Load Form Template
        var header_template = HBSUtils.getTemplate('business_rule/header')({newPage: true, moduleType: this.BUSINESS_RULE_CONSTANTS.BR_TYPE, br_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/business_rules'), change_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/change_business_rules'), problem_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/problem_business_rules'), ticket_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/ticket_task_business_rules'), change_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/change_task_business_rules'), problem_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/problem_task_business_rules')});
        jQuery("#br_title_bar").html(header_template);

        function NewPageObj() {
            HBSComponent.apply(this, arguments);
        }
        new NewPageObj({
            el: "#form_br",
            compiledTemplateFn: this.BUSINESS_RULE_CONSTANTS.TEMPLATES['form'],
            data: Object.assign({}, metaData, {
                disableAppliesTo: this.BUSINESS_RULE_CONSTANTS.APPLY_TO_AGENTS_ONLY,
                hideAppliesTo: this.BUSINESS_RULE_CONSTANTS.HIDE_APPLIES_TO,
                hideAdvancedSettingCta: this.BUSINESS_RULE_CONSTANTS.HIDE_ADVANCED_SETTINGS_CTA
            })
        });

        var data = { modules: [this.BUSINESS_RULE_CONSTANTS.BR_TYPE, this.BUSINESS_RULE_CONSTANTS.USER]};
        if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE == "service_request"){
            data = { modules: this.BUSINESS_RULE_CONSTANTS.MODULES_FOR_EDIT};
        }

        if (this.BUSINESS_RULE_CONSTANTS.INCLUDE_SYSTEM_MODULE) {
            if (this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'ticket') {
                strategyUtils.requireStrategy('ticket_additional_modules', (ticket_additional_modules) => {
                    data.modules = data.modules.concat(ticket_additional_modules)
                });
            } else {
                data.modules = data.modules.concat([this.BUSINESS_RULE_CONSTANTS.SYSTEM]);
            }
        }

        this.renderConditionWidget(data,[]);
        var action_data = { action_data: this.BUSINESS_RULE_CONSTANTS.UI_ACTIONS};
        this.renderActionWidget(action_data, []);
        moveFormBrUtil.bindBannerEvent();
        jQuery('#businessrule_validation').hide();
        jQuery('#rule-name').focus();
    };

    //check here
    this.paintEditPage = function () {
        // Load data, and compile form template with data
        function EditPageObj() {
            HBSComponent.apply(this, arguments);
        }
        new EditPageObj({
            el: "#form_br",
            data: Object.assign({}, this.ruleData, {
                disableAppliesTo: this.BUSINESS_RULE_CONSTANTS.APPLY_TO_AGENTS_ONLY,
                hideAppliesTo: this.BUSINESS_RULE_CONSTANTS.HIDE_APPLIES_TO,
                hideAdvancedSettingCta: this.BUSINESS_RULE_CONSTANTS.HIDE_ADVANCED_SETTINGS_CTA
            }),
            compiledTemplateFn: this.BUSINESS_RULE_CONSTANTS.TEMPLATES['form']
        });
        var isClonePage = pageType === this.BUSINESS_RULE_CONSTANTS.CLONE;

        if(isClonePage){
            var ruleNameNode = jQuery("#rule-name");
            ruleNameNode.val(I18n.t('js_translations.business_rules.copy_of') + ' ' + this.ruleData.name);
            ruleNameNode.focus();
        }
        var header_template = HBSUtils.getTemplate('business_rule/header')({editPage: true, moduleType: this.BUSINESS_RULE_CONSTANTS.BR_TYPE, brTitle: jQuery("#rule-name").val(), br_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/business_rules'), change_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/change_business_rules'), problem_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/problem_business_rules'), ticket_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/ticket_task_business_rules'), change_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/change_task_business_rules'), problem_task_url: ESM_UTILS.url_generator(this.metaData.current_workspace_id, '/admin/problem_task_business_rules')});
        jQuery("#br_title_bar").html(header_template);
        // populate other fields
        jQuery('.applicable_for').val(this.ruleData.user_type);
        jQuery('.applies_for').val(this.ruleData.form_type);
        this.formType = this.ruleData.form_type;
        this.userType = this.ruleData.user_type;
        jQuery('#br_state').val(this.ruleData.state);
        if(this.ruleData.condition_data["all"] !== undefined){
            jQuery("#all_radio").attr('checked', 'checked');
        } else{
            jQuery("#any_radio").attr('checked', 'checked');
        }

        // bring in condition widget
        var savedCond = this.ruleData.condition_data["all"] || this.ruleData.condition_data["any"] || [];
        var formattedData = brUtil.convertCondDataToWidget(savedCond);
        this.renderConditionWidget({ modules: this.getWidgetData(this.getUserType(),this.getFormType())}, formattedData);

        // bring in action widget
        var isBackendRule = (this.ruleData.rule_type == "both");
        var action_data = { action_data: isBackendRule ? this.BUSINESS_RULE_CONSTANTS.BACKEND_ACTIONS : this.BUSINESS_RULE_CONSTANTS.UI_ACTIONS};
        var savedAction = [];
        // Hide if it is a validation rule - Applicable on Edit Form
        if(!this.ruleData.is_validation){
            savedAction = this.ruleData.action_data["action"] || [];
        }
        this.renderActionWidget(action_data, savedAction);
        if (!moveFormBrUtil.renderMoveBannerIfNeeded(savedAction)) {
            moveFormBrUtil.bindBannerEvent();
        }
        if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change') {
            var isDisable = this.ruleData.user_type === this.BUSINESS_RULE_CONSTANTS.REQUESTER;
            brUtil.disableSelectOption('select.applies_for', this.BUSINESS_RULE_CONSTANTS.DISABLE_REQUESTER_EXECUTE_ON_OPTION, isDisable);
        }
        var isRestrictedFieldUsed = brUtil.isRestrictedUserFieldUsed;
        var $brForm = jQuery('#br_form');
        if(brUtil.notOldSandbox && !isClonePage && isRestrictedFieldUsed) {
            if(brUtil.hasManageRestrictedFieldGroupPlaceholders) {
                this.setRestrictedFieldWarningBanner(I18n.t('js_translations.user_field_groups.banner.private_fields_used_warning'))
            } else {
                $brForm.find('#form_br').addClass('inaccessble-pf-used');
                $brForm.find('.br_save').attr('disabled', 'disabled');
                this.setRestrictedFieldWarningBanner(I18n.t('js_translations.user_field_groups.banner.private_fields_access_warning'))
            }
        }
    };

    this.setRestrictedFieldWarningBanner = function(content) {
        jQuery('#br-edit-warning-banner').removeClass('hide').fsBanner({
            content: content,
            type: 'warning',
            canClose: false
        });
    }

    this.paintItems = function (response) {
        var self = this;
        var listingTemplate = HBSUtils.getTemplate('business_rule/items');
        var businessRules = response.business_rule,
            result = {global: [], local: []};
        if(this.metaData.brListContainer === "#service_request_br_list"){
                var catalogItems = this.metaData.catalogItems;
                businessRules.each(function(rule){
                    if(catalogItems[rule.item_id] !== undefined){
                        rule.item_name = catalogItems[rule.item_id]
                        rule.disabled = false;
                    }else{
                        rule.disabled = true;
                    }
                    
                })
        }
        if(this.metaData){
            var _this = this;
            _.filter(businessRules, function(item){
              if(item.workspace_id === _this.metaData.global_workspace_id)
                result['global'].push(item);
              else if(item.workspace_id === _this.metaData.current_workspace_id)
                result['local'].push(item);
            });
            var global_rulesData = listingTemplate({br: result['global'], current_workspace_id: this.metaData.current_workspace_id, stringified_ws_id: this.metaData.global_workspace_id.toString(), notOldSandbox: brUtil.notOldSandbox}),
                local_rulesData = listingTemplate({br: result['local'], current_workspace_id: this.metaData.current_workspace_id, stringified_ws_id: this.metaData.current_workspace_id.toString(), notOldSandbox: brUtil.notOldSandbox}),
                global_container = jQuery(self.metaData.brListContainer.replace('#', '#global_')),
                local_container = jQuery(self.metaData.brListContainer.replace('#', '#local_')),
                totalGlobalRules = result['global'].length,
                totalLocalRules = result['local'].length;
            
            if(totalGlobalRules == 0){
                global_container.closest('.br-items').hide();
            }else{
                global_container.closest('.br-items').show();
                global_container.append(global_rulesData);
            }
            if(totalLocalRules == 0){
                local_container.closest('.br-items').hide();
            }else{
                local_container.closest('.br-items').show();
                local_container.append(local_rulesData);
            }
            
            if(!(totalGlobalRules + totalLocalRules) || (self.metaData.brListContainer == '#service_request_br_list')) {
                jQuery(self.metaData.brListContainer+'_id').find('.toggle-workspace-list').addClass('hide');
            }
           
        }
        else{
            rulesData = listingTemplate({br: businessRules});
            jQuery(self.metaData.brListContainer).append(rulesData);
        }
        jQuery(this.fetchListContainer()).find('.toggle-button').itoggle({
            checkedLabel: 'On',
            uncheckedLabel: 'Off'
        }).change(function (event, skip) {
            if (skip) return;
            var inputElement = jQuery(this);
            inputElement.attr('data-item-id');
            var isActive = inputElement.is(":checked");
            var keySuffix;
            var msgType;
            if (isActive) {
                keySuffix = 'activate';
                msgType = 'success';
            } else {
                keySuffix = 'deactivate';
                msgType = 'warning';
            }
            var id = inputElement.attr('data-item-id');
            privateApiAjax({
                url: brUtil.businessRuleUrl(self.metaData.current_workspace_id, self.BUSINESS_RULE_CONSTANTS, '/' + id + '/update_state'),
                type: 'POST',
                data: ItilUtil.protoJSONStringify({"state": isActive}),
                success: function(response) {
                    ItilUtil.showToastr(I18n.t('js_translations.business_rules.success' + '.' + keySuffix), msgType);
                },
                error: function(error) {
                    ItilUtil.showToastr(JSON.parse(error.responseText).errors[0].message, 'warning');
                    inputElement.attr('checked', false).trigger('change', true);
                }
            });
        });
        // highlight newly created active rule
        setTimeout(highlightRule(self.metaData.brListContainer), 1000);
        
        // Call completion callback if provided
        if (this.metaData.onBRLoadComplete) {
            this.metaData.onBRLoadComplete();
        }
    };

    // To display toast message after going to listing page.
    this.displayToastersOnLoad = function () {
        var getStoredToastValue = ItilUtil.sessionStorage.get('brule-toast-succmsg');
        var key;
        // Display toast message if any
        if (getStoredToastValue) {
            if (getStoredToastValue === 'create' || getStoredToastValue === 'update' ||  getStoredToastValue === 'delete') {
                key = 'js_translations.business_rules.success';
            }
            var translationKey = key + '.' + getStoredToastValue;
            ItilUtil.sessionStorage.remove('brule-toast-succmsg');
            var toastMsg = I18n.t(translationKey);
            ItilUtil.showToastr(toastMsg, "success");
        }
    };

    this.createSuccessHandler = function (resp) {
        // set toast message to be shown in index page loading
        ItilUtil.sessionStorage.set('brule-toast-succmsg', 'create');
        if (resp.business_rule.state === "active") {
            // highlight and scroll to newly created active rule
            ItilUtil.sessionStorage.set('br-highlight-id', resp.business_rule.id);
        }
        window.location.href = ESM_UTILS.url_generator(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS.REDIRECT_URL);
    };

    this.updateSuccessHandler = function () {
        // set toast message to be shown in index page loading
        ItilUtil.sessionStorage.set('brule-toast-succmsg', 'update');
        window.location.href = ESM_UTILS.url_generator(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS.REDIRECT_URL);
    };

    this.errorHandler = function (resp) {
        if (resp.status === 404) {
            ItilUtil.handleCommonAjaxErrorsHbs(resp.status);
        }
        var respText = jQuery.parseJSON(resp.responseText);
        var toastMsg;
        if (respText.errors) {
            toastMsg = respText.errors[0].message
        } else {
            toastMsg = respText.message;
        }
        ItilUtil.showToastr(toastMsg, "error");
    };

    this.buildPayload = function () {
        var payload =  {
            "name": jQuery("#rule-name").val(),
            "description": jQuery("#rule-desc").val(),
            "module_type": this.BUSINESS_RULE_CONSTANTS.BR_TYPE,
            "user_type": jQuery(".applicable_for :selected").val(),
            "form_type": jQuery(".applies_for :selected").val(),
            "is_reversible": jQuery("#revert").is(":checked"),
            "is_validation": brUtil.isValidationRule(),
            "condition_data": this.formConditionData(),
            "action_data": BRConfigDataTransformer.serializeActiondata(this.getActionData(), this.BUSINESS_RULE_CONSTANTS.ACTION_SUB_FORM_MAPPING.serialize),
            "state": jQuery("#br_state").val(),
            "rule_type": (brUtil.isBackendRule() ? "both" : "client_side")
        }
        if(jQuery("#item-name").length){
            payload["item_id"] = parseInt(jQuery("#item-name").attr("data-id"));
        }
        return payload;
    };

    this.getActionData = function(){
        if(brUtil.isValidationRule()){
            return {"action": [{"name": [brUtil.getValidationErrorMessage()], "property": "message"}]}
        } else{
            var listOfActions = jQuery('#businessrule_action').conditionFilter({'get_data': true, 'fieldsJSON': this.actionDataSource, 'meta_data': this.lookupFields, 'hasMultiLevelValArray': brUtil.isNewSrRules() });
            // refactoring according to business rule need.
            listOfActions.forEach(function(action){
                var fieldName = action["value"];
                var propertyName = action["name"];
                action["property"] = propertyName;
                action["name"] = fieldName;
                delete action["operator"];
                delete action["value"];
            });
            return {"action": listOfActions};
        }
    };


    this.formConditionData = function(){
        var conditionData = this.getConditionData();
        var condToSave = brUtil.convertCondDataToSave(conditionData, this.conditionDataSource);
        var type = jQuery('#condition_choicelist :checked').val();
        var dataToSave = {};
        dataToSave[type] = condToSave;
        return dataToSave;
    };

    this.getConditionData = function(){
        var conditionData = jQuery('#businessrule_filter').conditionFilter({
                'get_data': true,
                'no_value_ops_list': ['is_empty', 'is_not_empty'],
                'fieldsJSON': this.conditionDataSource,
                'meta_data': this.lookupFields
            });

        if(brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change') {
            //From filter-component getting column_name instead of name if field_obj.field_type == 'custom_multi_select_dropdown' && field_obj.column_name.startsWith('mscf_')
            module_obj = _.find(this.conditionDataSource, function (obj) { return obj.name == brUtil.BUSINESS_RULE_CONSTANTS.BR_TYPE });
            conditionData.forEach(function(condition) {
                if(condition.field_type === "custom_multi_select_dropdown") {
                    ms_field = _.find(module_obj.choices, function (obj) { return obj.column_name == condition.name; });
                    condition.name = ms_field.name;
                }
            })
        }
        return conditionData;
    };

    /**
     * Checks if any formula field exists in conditions by reading field names directly from DOM
     * This avoids calling getConditionData() which can trigger validation errors on incomplete rows
     * @returns {Boolean} - True if at least one formula field exists in conditions
     */
    this.hasFormulaFieldInConditionsDOM = function() {
        if (!this.conditionDataSource) {
            return false;
        }
        var self = this;

        return jQuery('#businessrule_filter .filter-row').toArray().some(function(row) {
            var $nameField = jQuery(row).find('.filter-selected[data-type="name"]');
            if ($nameField.length) {
                var fieldName = $nameField.attr('value');
                var multilevelKey = $nameField.attr('multilevel_key');
                return fieldName && multilevelKey && brUtil.isFormulaField(fieldName, multilevelKey, self.conditionDataSource);
            }
            return false;
        });
    };

    // creates a new business rule
    this.createFn = function () {
        privateApiAjax({
            type: "POST",
            url: brUtil.businessRuleUrl(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS),
            data: ItilUtil.jsonStringifyWrapper(this.buildPayload()),
            contentType: "application/json",
            success: this.createSuccessHandler.bind(this),
            error: this.errorHandler.bind(this),
        });
    };

    this.updateFn = function () {
        var payload = this.buildPayload();
        payload.id = this.ruleData.id;
        privateApiAjax({
            type: "PUT",
            url: brUtil.businessRuleUrl(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS, '/' + this.ruleData.id),
            data: ItilUtil.jsonStringifyWrapper(this.buildPayload()),
            contentType: "application/json",
            success: this.updateSuccessHandler.bind(this),
            error: this.errorHandler.bind(this),
        });
    };

    this.getWidgetData = function(applies_for, applicable_for){
        if((applies_for === this.BUSINESS_RULE_CONSTANTS.AGENT || applies_for === this.BUSINESS_RULE_CONSTANTS.REQUESTER) && (applicable_for === this.BUSINESS_RULE_CONSTANTS.NEW_FORM || applicable_for === this.BUSINESS_RULE_CONSTANTS.BOTH)){
            modules = [this.BUSINESS_RULE_CONSTANTS.BR_TYPE, this.BUSINESS_RULE_CONSTANTS.USER];
            if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === "service_request"){
                modules = this.BUSINESS_RULE_CONSTANTS.MODULES_FOR_EDIT;
            }
        } else if(applies_for === this.BUSINESS_RULE_CONSTANTS.BOTH && (applicable_for === this.BUSINESS_RULE_CONSTANTS.NEW_FORM || applicable_for === this.BUSINESS_RULE_CONSTANTS.BOTH)){
            modules = [this.BUSINESS_RULE_CONSTANTS.BR_TYPE, this.BUSINESS_RULE_CONSTANTS.USER];
            if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === "service_request"){
                modules = this.BUSINESS_RULE_CONSTANTS.MODULES_FOR_EDIT;
            }
        } else if((applies_for === this.BUSINESS_RULE_CONSTANTS.AGENT || applies_for === this.BUSINESS_RULE_CONSTANTS.REQUESTER) && applicable_for === this.BUSINESS_RULE_CONSTANTS.EDIT_FORM){
            modules = this.BUSINESS_RULE_CONSTANTS.ALL_MODULES;
        } else if(applies_for === this.BUSINESS_RULE_CONSTANTS.BOTH && applicable_for === this.BUSINESS_RULE_CONSTANTS.EDIT_FORM){
            modules = this.BUSINESS_RULE_CONSTANTS.ALL_MODULES;
        }

        if (this.BUSINESS_RULE_CONSTANTS.INCLUDE_SYSTEM_MODULE) {
            if (this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'ticket') {
                strategyUtils.requireStrategy('ticket_additional_modules', (ticket_additional_modules) => {
                    modules = modules.concat(ticket_additional_modules)
                });
            } else {
                modules = modules.concat([this.BUSINESS_RULE_CONSTANTS.SYSTEM]);
            }
        }
        if (applies_for === this.BUSINESS_RULE_CONSTANTS.AGENT && applicable_for == this.BUSINESS_RULE_CONSTANTS.EDIT_FORM) {
            if (!modules.includes(this.BUSINESS_RULE_CONSTANTS.MOVE_FORM.name)) {
                modules = modules.concat(this.BUSINESS_RULE_CONSTANTS.MOVE_FORM.name);
            }
        } else {
            modules = _.without(modules, this.BUSINESS_RULE_CONSTANTS.MOVE_FORM.name);
        }

        return modules;
    };

    this.fetchListContainer = function(){
        var global_container = this.metaData.brListContainer.replace('#', '#global_'),
            local_container = this.metaData.brListContainer.replace('#', '#local_'),
            container = [global_container, local_container];
        return container.join(',');
    }

    // loads list of business rules
    this.loadFn = function () {
        window.metaData = this.metaData;
        var MODULE_BR = 'business_rule';
        var listContainer = this.fetchListContainer();
        privateApiAjax({
            type: "GET",
            url: brUtil.businessRuleUrl(this.metaData.current_workspace_id, this.BUSINESS_RULE_CONSTANTS),
            contentType: "application/json",
            success: this.paintItems.bind(this),
            error: function() {
                // Call error handler if provided
                if (this.metaData.onBRLoadError) {
                    this.metaData.onBRLoadError();
                }
            }.bind(this)
        });

        // bind click events — opens shared DeleteConfirmationModal; confirm delete is handled below via fs-react-mfe-on-message (deleteConfirmationModalConfirm)
        jQuery(listContainer).on('click', '.br-delete-link', jQuery.proxy(function(event) {
            event.preventDefault();
            var self = this;
            var $link = jQuery(event.currentTarget);
            var brId = $link.data('brId');
            if (!brId) {
                return;
            }
            window.dispatchEvent(new CustomEvent('fs-react-mfe-post-message', {
                detail: {
                    actionName: 'openDeleteConfirmationModal',
                    selector: '#fs-shared-delete-confirmation-modal-host',
                    data: {
                        isOpen: true,
                        moduleName: MODULE_BR,
                        itemName: $link.data('brName') || '',
                        deleteUrl: brUtil.businessRuleUrl(self.metaData.current_workspace_id, self.BUSINESS_RULE_CONSTANTS, '/' + brId),
                        redirectUrl: ESM_UTILS.url_generator(self.metaData.current_workspace_id, self.BUSINESS_RULE_CONSTANTS.REDIRECT_URL),
                    },
                },
            }));
        }, this));

        function deleteBusinessRule(payload) {
            privateApiAjax({
                url: payload.deleteUrl,
                type: 'delete',
                success: function () {
                    ItilUtil.sessionStorage.set('brule-toast-succmsg', 'delete');
                    window.location = payload.redirectUrl;
                },
                error: function () {
                    ItilUtil.showToastr(I18n.t('js_translations.common.something_went_wrong'), 'error');
                },
            });
        }

        function onBrDeleteTrigger(event) {
            var detail = event && event.detail;
            if (!detail || detail.action !== 'deleteConfirmationModalConfirm') return;
            var payload = detail.payload;
            if (!payload || payload.moduleName !== MODULE_BR || !payload.deleteUrl) return;
            deleteBusinessRule(payload);
        }

        if (!window.__fsBrDeleteConfirmationConfirmBound) {
            window.__fsBrDeleteConfirmationConfirmBound = true;
            window.addEventListener('fs-react-mfe-on-message', onBrDeleteTrigger);
        }
    };
    this.getFormType = function(){
        return jQuery(".applies_for :selected").val();
    };
    this.getUserType = function(){
        return jQuery(".applicable_for :selected").val();
    };

    this.validateFilter = function(){
        var hasError = false;
        var moduleData =  this.getWidgetData(this.getUserType(),this.getFormType());
        var errorModule = _.difference(this.BUSINESS_RULE_CONSTANTS.ALL_MODULES, moduleData);
        errorModule.each(function(mod) {
            var filter = jQuery('#businessrule_filter').find('[multilevel_key="'+mod+'"]').parent();
            if(filter.length >0  ) {
                hasError = true;
                brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.'+mod));
                jQuery('#businessrule_filter_btn').prop("disabled", true);
            }      
        });
         if(!hasError) {
            jQuery('#businessrule_filter_btn').prop("disabled", false);
            var formattedData = [];
            this.getConditionData().each(function(condition) {
                if(condition.name!=undefined){
                    formattedData.push({'name': condition.name, 'operator': condition.operator, 'value': condition.value, 'parent_name': condition.parent_name});
                }
            });
            this.renderConditionWidget({modules: moduleData}, formattedData);
            // render action widget with saved data again.
            if (!brUtil.isValidationRule()){
                var savedAction = this.getActionData();
                var actionData = { action_data: brUtil.isBackendRule() ? this.BUSINESS_RULE_CONSTANTS.BACKEND_ACTIONS : this.BUSINESS_RULE_CONSTANTS.UI_ACTIONS};
                this.renderActionWidget(actionData, savedAction["action"]);
            }
        }
    };

    this.validateWarning = function(e, moduleData, formattedData, type, isFormChange, confirmCallback) {
        var self = this;
        brUtil.showConfirmationModal({
            onConfirm: function() {
                if (type == "condition") {
                    if (isFormChange) {
                        jQuery(".applies_for").val(e.val).trigger("change", true);
                        self.formType = e.val;
                    } else {
                        jQuery(".applicable_for").val(e.val).trigger("change", true);
                        self.userType = e.val;
                    }
                    self.metaData = Object.assign({}, self.metaData, brUtil.constructMetaData(this.lookupFields, "condition"));
                    self.renderConditionWidget({modules: moduleData}, formattedData);
                } else {
                    self.metaData = Object.assign({}, self.metaData, brUtil.constructMetaData(this.lookupFields, "action"));
                    var backendCheckbox = jQuery("#backend");
                    var backend = backendCheckbox.val();
                    backendCheckbox.val(backend).trigger("click", true);
                    self.renderActionWidget(moduleData, formattedData);
                }
                if (confirmCallback) {
                    confirmCallback();
                }
            }
        });
    };
    this.validateCondition = function(e, isFormChange) {
        var hasError = false;
        var moduleData;
        if (isFormChange){
            moduleData = this.getWidgetData(this.getUserType(), e.val);
        } else {
            moduleData = this.getWidgetData(e.val, this.getFormType());
        }
        var errorModule = _.difference(this.BUSINESS_RULE_CONSTANTS.ALL_MODULES, moduleData);
        var formattedData = [];
        this.getConditionData().each(function(condition) {
                if(condition.name!=undefined && !(errorModule.indexOf(condition.parent_name) > -1)){
                    formattedData.push({'name': condition.name, 'operator': condition.operator, 'value': condition.value, 'parent_name': condition.parent_name});
                } else if(errorModule.indexOf(condition.parent_name) > -1) {
                    hasError = true;
                }
        });
        if(jQuery('#businessrule_filter').find('.filter-error').length > 0){
            e.preventDefault();
            return false;
        }
        var currSavedDataLength = formattedData.length;
        if (isFormChange){
            formattedData = brUtil.sanitizeSavedConditions(formattedData, e.val, this.userType);
        } else{
            formattedData = brUtil.sanitizeSavedConditions(formattedData, this.formType, e.val);
        }
        var newSavedDataLength = formattedData.length;
        if(currSavedDataLength > newSavedDataLength){
            hasError = true;
        }

        return {
          hasError: hasError,
          moduleData: moduleData,
          formattedData: formattedData
        }; 
    };

     this.validateAction = function(e, triggerEvent, isFormChange){
        var hasError = false;
        var data = this.getActionData();
        if(jQuery('#businessrule_action').find('.filter-error').length > 0){
            e.preventDefault();
            return false;
        }
        var actionFieldsConfig = brUtil.BUSINESS_RULE_CONSTANTS.ALLOWED_ACTION_FIELDS_CONFIGURATION;
        var editFormSpecificActionFields = actionFieldsConfig && actionFieldsConfig.EDIT_FORM_FIELDS;
        var savedData = [];
        var userType, formType;

        if(triggerEvent === 'backendConfigChange') {//Utilize the saved values
            userType = this.userType;
            formType = this.formType;
        } else {//Utilize the changed values
            userType = isFormChange ? this.userType : e.val;
            formType = isFormChange ? e.val : this.formType;
        }

        data["action"].each(function(action) {
            var isInValid = false;
            if (triggerEvent === 'backendConfigChange' && ((action.property == "hide") || (action.property == "show"))) {
                isInValid = true;
            } else if (triggerEvent === 'appliesForChange' && brUtil.isNewSrRules() && action.name.includes('description_html')) {
                isInValid = true;
            } else if(actionFieldsConfig) {
                if(userType != brUtil.BUSINESS_RULE_CONSTANTS.AGENT && actionFieldsConfig.AGENT_FIELDS ) {
                    isInValid = actionFieldsConfig.AGENT_FIELDS.some(item => action.name.includes(item));
                }
                if(!isInValid && userType != brUtil.BUSINESS_RULE_CONSTANTS.REQUESTER && actionFieldsConfig.REQUESTER_FIELDS) {
                    isInValid = actionFieldsConfig.REQUESTER_FIELDS.some(item => action.name.includes(item));
                }
                if(!isInValid && formType != brUtil.BUSINESS_RULE_CONSTANTS.NEW_FORM && actionFieldsConfig.NEW_FORM_FIELDS) {
                    isInValid = actionFieldsConfig.NEW_FORM_FIELDS.some(item => action.name.includes(item));
                }
                if(!isInValid && formType != brUtil.BUSINESS_RULE_CONSTANTS.EDIT_FORM && actionFieldsConfig.EDIT_FORM_FIELDS) {
                    isInValid = actionFieldsConfig.EDIT_FORM_FIELDS.some(item => action.name.includes(item));
                }
                
            }

            if(isInValid) {
                hasError = true;
            }
            else {
                savedData.push(action);
            }
        });

        var actionData = { action_data: brUtil.isBackendRule() ? this.BUSINESS_RULE_CONSTANTS.BACKEND_ACTIONS : this.BUSINESS_RULE_CONSTANTS.UI_ACTIONS};

        return {
          hasError: hasError,
          actionData: actionData,
          savedData: savedData
        };
    };

    jQuery('#business_rule_submit').on('click', jQuery.proxy(function(e) {
        e.preventDefault();
        var hasTicket = false;
        var conditionData  = this.getConditionData();
        var conditionArray = [];
        // limit validation for max. no of conditions
        if(conditionData.length > this.BUSINESS_RULE_CONSTANTS.MAX_CONDITION_LIMIT){
            ItilUtil.showToastr( I18n.t('js_translations.business_rules.validation_error.max_limit', {
                num: this.BUSINESS_RULE_CONSTANTS.MAX_CONDITION_LIMIT,
                type: I18n.t('js_translations.business_rules.validation_error.conditions')
            }), "error");
            return false;
        }
        conditionData.each(function(condition) {
            if(condition.parent_name == this.BUSINESS_RULE_CONSTANTS.BR_TYPE){
                hasTicket = true;
                conditionArray.push(condition.name);
            }
        });
        var actionData = this.getActionData();
        // limit validation for max. no of actions
        if(!brUtil.isValidationRule() && actionData["action"].length > this.BUSINESS_RULE_CONSTANTS.MAX_ACTION_LIMIT){
            ItilUtil.showToastr( I18n.t('js_translations.business_rules.validation_error.max_limit', {
                num: this.BUSINESS_RULE_CONSTANTS.MAX_ACTION_LIMIT,
                type: I18n.t('js_translations.business_rules.validation_error.actions')
            }), "error");
            return false;
        }
        var conditionComponentDiv = jQuery('#businessrule_filter');
        var actionComponentDiv = jQuery('#businessrule_action');
        conditionArray.each(function(prop) {
            var inAction = false;
            var filter = actionComponentDiv.find('div[value="'+prop+'"]').parent();
            if(filter.length > 0) {
                inAction = true;
                brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.both_action_and_condition'));
                return false;
            }
            var filter = conditionComponentDiv.find('div[value="'+prop+'"]').parent();
            if(filter.length > 0 && inAction) {
                brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.both_action_and_condition'));
                return false;
            }
        });
        // validate ticket type for new or both forms
        var filter = actionComponentDiv.find('div[value="'+this.BUSINESS_RULE_CONSTANTS.BR_TYPE_TYPE_FIELD+'"]').parent();
        if(filter.length > 0 && this.getFormType() != this.BUSINESS_RULE_CONSTANTS.EDIT_FORM) {
            brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.type_field'));
            return false;
        }

        var isBackend = brUtil.isBackendRule();
        if(hasTicket){
            var unpermittedActions = ['disable'];
            if(isBackend){
                unpermittedActions.push('enable');
            }
            // Enable alone permitted for non-backend operations
            unpermittedActions.each(function(act) {
                var filter = actionComponentDiv.find('div[value="'+act+'"]').parent();
                if(filter.length > 0) {
                    brUtil.renderErrorMessage(filter, I18n.t('js_translations.business_rules.validation_error.action'));
                    return false;
                }
            });
        }
        // if any error exists out of filter component, do not allow form to get submitted.
        if(jQuery('.filter-error').length > 0){
            return false;
        }
        this.submitFn();
    },this));

    jQuery(document).on('click','#backend', jQuery.proxy(function(e,data) {
        if(!data && !brUtil.isValidationRule()) {
          var actionValidator = this.validateAction(e, 'backendConfigChange');
          if (actionValidator.hasError) {
            if (brUtil.isBackendRule()) {
              this.validateWarning(e, actionValidator.actionData, actionValidator.savedData, "action");
            }
            e.preventDefault();
            return false;
          }
          this.renderActionWidget(actionValidator.actionData, actionValidator.savedData);
        }
     },this));


    jQuery(document).on('select2-selecting', '.applies_for',  jQuery.proxy(function(e) {
      let conditionValidator = this.validateCondition(e, true);
      let actionValidator = this.validateAction(e, 'appliesForChange', true);
    
      if(conditionValidator.hasError || actionValidator.hasError) {
        e.preventDefault();
        jQuery(".applies_for").val(this.formType).trigger("change",true);
        this.validateWarning(e, conditionValidator.moduleData, conditionValidator.formattedData, "condition", true, function() {
          this.renderActionWidget(actionValidator.actionData, actionValidator.savedData);
        }.bind(this));
        return false;
      }
      this.formType = e.val;
      this.renderConditionWidget({modules: conditionValidator.moduleData}, conditionValidator.formattedData);
      this.renderActionWidget(actionValidator.actionData, actionValidator.savedData);
    },this));


    jQuery(document).on('select2-selecting', '.applicable_for',  jQuery.proxy(function(e) {
        // Show only "New Form" option for "Execute On" dropdown if 'Applies to' dropdown value is requester
        if(this.BUSINESS_RULE_CONSTANTS.BR_TYPE === 'change') {
            var isDisable = this.BUSINESS_RULE_CONSTANTS.REQUESTER === e.val;
            if(isDisable) jQuery("select.applies_for").val(this.BUSINESS_RULE_CONSTANTS.NEW_FORM).trigger("change",true);
            brUtil.disableSelectOption('select.applies_for', this.BUSINESS_RULE_CONSTANTS.DISABLE_REQUESTER_EXECUTE_ON_OPTION, isDisable);
        }
        let conditionValidator = this.validateCondition(e, false);
        let actionValidator = this.validateAction(e, 'applicableForConfigChange', false);
        if(conditionValidator.hasError || actionValidator.hasError) {
            e.preventDefault();
            this.validateWarning(e, conditionValidator.moduleData, conditionValidator.formattedData, "condition", false, function() {
                this.renderActionWidget(actionValidator.actionData, actionValidator.savedData);
            }.bind(this));
            jQuery(".applicable_for").val(this.userType).trigger("change", true);
            return false;
        } else {
            this.userType = e.val;
            this.renderConditionWidget({modules: conditionValidator.moduleData}, conditionValidator.formattedData);
            this.renderActionWidget(actionValidator.actionData, actionValidator.savedData);
        }
    },this));

    // function execution part
    this.loadPage();
}

});
