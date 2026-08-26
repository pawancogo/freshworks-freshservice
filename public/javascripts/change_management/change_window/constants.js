CHANGE_WINDOW_CONSTANTS = {
	API_URL_LIST :{
		CREATE: API_V2_PATH + "/{type}",
		SHOW: API_V2_PATH + "/{type}/{id}",
		CHANGE_FIELDS: API_V2_PATH + "/change_fields",
		GROUPS: API_V2_PATH + "/groups",
		AGENTS_GROUPS: API_V2_PATH + "/bootstrap/agents_groups",
		CHANGE_LINK: "/itil/changes/{id}",
		SERVICE_LINK: "/a/services/{id}",
		CHANGE_SEARCH: "/search/change_list_for_window",
		CAB_CHANGES_SEARCH: "/itil/changes/cab_change_search",
		MEETING_CHANGE_LIST: API_V2_PATH + "/cab_meetings/{id}/associated_changes",
		ATTENDEES_LIST: "/search/autocomplete/users_and_groups",
		MAP_CHANGES: API_V2_PATH + "/maintenance_windows/map_changes",
		OVERLAP: API_V2_PATH + "/change_windows/overlapping_windows",
		IMPACTED_SERVICES_LIST: API_V2_PATH + "/maintenance_windows/{id}/impacted-services",
		STATUS_PAGES: API_V2_PATH + "/ws/{workspaceId}/status-pages",
		STATUS_MAINTENANCE: API_V2_PATH + "/maintenance-windows/{window_id}/status-pages/{statusPageId}/maintenances/{status_page_ref_id}",
		STATUS_MAINTENANCES: API_V2_PATH + "/maintenance-windows/{window_id}/status-pages/maintenances",
		ASSET_SUBTYPES: API_V2_PATH + "/asset_types/subtypes",
		WORKSPACE: API_V2_PATH + "/workspaces/{id}"
	},

	SERVICE_REF_TYPE_ID: 105000000000000,

	STATUS_MAINTENANCE_STATUS: {
		0: 'js_translations.change_windows.schedule_maintenance.status.upcoming',
		1: 'js_translations.change_windows.schedule_maintenance.status.ongoing',
		2: 'js_translations.change_windows.schedule_maintenance.status.completed'
	},
	STATUS_MAINTENANCE_STATUS_COMPLETED: 2,

	STATUS_MAINTENANCE_STATUS_CLASS: {
		0: 'upcoming',
		1: 'ongoing',
		2: 'completed'
	},

	INTERVAL_LIST :{
		daily: "day",
		weekly: "week",
		monthly: "month"
	},
	WINDOW_TYPES: {
		MAINTENANCE_WINDOWS: "maintenance_windows",
		BLACKOUT_WINDOWS: "blackout_windows",
		CAB_MEETINGS: "cab_meetings"
	},
	CHANNEL_TYPES : {
		SCHEDULE_MAINTENANCE_CREATE: 'SCHEDULE_MAINTENANCE_CREATE',
		SCHEDULE_MAINTENANCE_DETAILS: 'SCHEDULE_MAINTENANCE_DETAILS',
		SCHEDULE_MAINTENANCE_DELETE: 'SCHEDULE_MAINTENANCE_DELETE',
		SCHEDULE_MAINTENANCE_POST_UPDATES: 'SCHEDULE_MAINTENANCE_POST_UPDATES',
		SCHEDULE_MAINTENANCE_LIST: 'SCHEDULE_MAINTENANCE_LIST',
		STATUS_PAGES_LIST: 'STATUS_PAGES_LIST'
	},

	DAY_LIST : {
		1: "monday",
		2: "tuesday",
		3: "wednesday",
		4: "thursday",
		5: "friday",
		6: "saturday",
		0: "sunday"
	},
	WEEKLY: "weekly"
}