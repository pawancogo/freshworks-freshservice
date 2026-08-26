
var CHANGE_LIFECYCLE_CONSTANTS = {
	// URL Constants follows here
	SHOW_STATE_FLOW_API_URL: API_V2_PATH + "/change_management/{id}",
	SHOW_STATE_FLOW_URL: "/admin/change_management/{id}",
	EDIT_STATE_FLOW_URL: "/admin/change_management/{id}/edit",
	PENDING_CHANGES_URL: API_V2_PATH + "/change_management/{id}/pending_changes",
	TOGGLE_STATE_URL: API_V2_PATH + "/change_management/{id}/toggle_state",
	PUBLISH_DRAFT_URL: API_V2_PATH + "/change_management/{id}/publish_draft",
	CREATE_PUBLISH_DRAFT_URL: API_V2_PATH + "/change_management/draft_and_publish",
	CHANGE_LIST_URL: "/itil/changes",
	REMOVED_STATE_CHANGES_URL: "/itil/changes/show_removed_state_changes?status={status}&stateflow_id={stateflow_id}",
	STATUS_LIST_API_URL: API_V2_PATH + "/change_management/status_list",
	LIST_VIEW_API_URL: API_V2_PATH + '/change_management',
	FIELDS_API_URL: API_V2_PATH + '/change_management/get_fields_data',
	CREATE_DRAFT_API_URL: API_V2_PATH + '/change_management/create_draft',
	UPDATE_DRAFT_API_URL: API_V2_PATH + "/change_management/{id}/update_draft",
	UPDATE_API_URL: API_V2_PATH + "/change_management/{id}/update_properties",
	LIFECYCLE_LIST_URL: "/admin/change_management/",

	// Status Constants follows here
	DRAFT_STATE: "1",
	INACTIVE_STATE: "2",
	ACTIVE_STATE: "3",
	TYPE_NA: -1,

	FIELD_ID_MAP: {change_reason: -1, change_impact: -2, change_plan: -3, backout_plan: -4, approval_status: -5},

	TEMPLATES: {
		LIST_VIEW: "change_management/change_lifecycle/templates/list-view",
		SHOW: "change_management/change_lifecycle/templates/show",
		EDIT: "change_management/change_lifecycle/templates/edit",
		RULE_ITEMS: "change_management/change_lifecycle/templates/rule-items",
		LOCK_FIELDS: "change_management/change_lifecycle/templates/lock_fields",
		MANDATORY_FIELDS: "change_management/change_lifecycle/templates/mandatory_fields",
		PUBLISHED_DETAILS: "change_management/change_lifecycle/templates/published_details",
		CHEVRON_VIEW: "change_management/change_lifecycle/templates/chevron-view"
	}
}