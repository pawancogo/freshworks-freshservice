var MODULE_VISIBILITY = {
    GLOBAL: 0,
    LOCAL: 1,
    GLOBAL_AND_LOCAL: 2,
    BELONGS_TO_WORKSPACE: 3
};

var SEARCH_QUERY = {
    WORKSPACE_PATH: 0,
    GLOBAL: 1,
    WORKSPACE_AS_PARAM: 2,
    BELONGS_TO: 3
};

var LOOKUP_DATA_SOURCE_MAP = {
		LOCATION: 1,
		REQUESTER: 2,
		AGENT: 3,
		USER: 5,
		DEPARTMENT: 6,
};

var MULTI_SELECT_WORKSPACE_INPUT_TYPES = {
	MULTI_SELECT_DROPDOWN: 'multi-select-dropdown-field',
	AUTO_COMPLETE: 'auto-complete'
};

var MODULE_URL_PATTERNS = {
    msp: {
        field_prop_department_link: function(options) {
            if(!options || !options.workspaceId) {
                throw new Error('workspaceId is required for department_form URL');
            }
            return '/a/clients/' + options.workspaceId + '?current_tab=departments';
        },
        field_prop_group_link: '/ws/1/admin/agent_groups'
    },
    itsm: {
        field_prop_department_link: '/itil/departments',
        field_prop_group_link: function(options) {
            if(!options || !options.workspaceId) {
                throw new Error('workspaceId is required for group_form URL');
            }
            return ESM_UTILS.url_generator(options.workspaceId, "/admin/agent_groups");
        }
    }
};

var WORKSPACE_STRATEGIES = {
    msp: {
        module_visibility: {
            tags: MODULE_VISIBILITY.GLOBAL,
            closure_rules: MODULE_VISIBILITY.GLOBAL,
            agent_permissions: MODULE_VISIBILITY.GLOBAL
        },
        element_scope: {
            field_prop_department_link: MODULE_VISIBILITY.LOCAL,
            field_prop_group_link: MODULE_VISIBILITY.GLOBAL_AND_LOCAL
        },
        search: {
            requesters: SEARCH_QUERY.BELONGS_TO,
            requester_groups: SEARCH_QUERY.WORKSPACE_AS_PARAM,
            locations: SEARCH_QUERY.WORKSPACE_AS_PARAM,
            departments: SEARCH_QUERY.WORKSPACE_AS_PARAM,
            agents: SEARCH_QUERY.BELONGS_TO,
			users: SEARCH_QUERY.BELONGS_TO,
        },
        module_fields_visibility: {
            default_requester_location_id: {
                visibility: MODULE_VISIBILITY.LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.LOCATION,
                name: 'locations'
            },
            default_requester_department_ids: {
                visibility: MODULE_VISIBILITY.LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.DEPARTMENT,
                name: 'departments'
            },
            default_department_id: {
                visibility: MODULE_VISIBILITY.LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.DEPARTMENT,
                name: 'departments'
            },
            default_requester_id: {
                visibility: MODULE_VISIBILITY.LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.REQUESTER,
                name: 'requesters'
            },
            default_requester_requester_group_ids: {
                visibility: MODULE_VISIBILITY.GLOBAL_AND_LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.REQUESTER,
                name: 'requester_groups'
            },
            default_agent: {
                visibility: MODULE_VISIBILITY.BELONGS_TO_WORKSPACE,
                data_source: LOOKUP_DATA_SOURCE_MAP.AGENT,
                name: 'agents'
            },
            default_user: {
                visibility: MODULE_VISIBILITY.BELONGS_TO_WORKSPACE,
                data_source: LOOKUP_DATA_SOURCE_MAP.USER,
                name: 'users'
            },
            default_created_by: {
                visibility: MODULE_VISIBILITY.LOCAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.REQUESTER,
                name: 'requesters'
            }
        },
        remove_workspace: {
            requester_id: true,
            department_id: true,
        },
        module_as_query_param: {
            service_catalog: true
        },
		multi_select_input_type: MULTI_SELECT_WORKSPACE_INPUT_TYPES.AUTO_COMPLETE,
        all_users: SEARCH_QUERY.BELONGS_TO,
        remove_email: false,
        is_shared_catalog: true
    },
    itsm: {
        element_scope: {
            field_prop_department_link: MODULE_VISIBILITY.GLOBAL_AND_LOCAL,
            field_prop_group_link: MODULE_VISIBILITY.LOCAL
        },
        search: {
            requesters: SEARCH_QUERY.GLOBAL,
            requester_groups: SEARCH_QUERY.GLOBAL,
            locations: SEARCH_QUERY.GLOBAL,
            departments: SEARCH_QUERY.GLOBAL,
						agents: SEARCH_QUERY.GLOBAL,
						users: SEARCH_QUERY.GLOBAL,
        },
        module_fields_visibility: {
            default_requester_location_id: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.LOCATION,
                name: 'locations'
            },
            default_requester_department_ids: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.DEPARTMENT,
                name: 'departments'
            },
            default_department_id: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.DEPARTMENT,
                name: 'departments'
            },
            default_requester_id: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.REQUESTER,
                name: 'requesters'
            },
            default_requester_requester_group_ids: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                name: 'requester_groups'
            },
            default_agent: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.AGENT,
                name: 'agents'
            },
            default_user: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.USER,
                name: 'users'
            },
            default_created_by: {
                visibility: MODULE_VISIBILITY.GLOBAL,
                data_source: LOOKUP_DATA_SOURCE_MAP.REQUESTER,
                name: 'requesters'
            }
        },
		multi_select_input_type: MULTI_SELECT_WORKSPACE_INPUT_TYPES.MULTI_SELECT_DROPDOWN,
        remove_email: true,
        is_shared_catalog: false
    }
};
