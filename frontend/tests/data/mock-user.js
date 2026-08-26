// window.USER_ATTRIBUTES.agent

export const MOCK_USER_DATA = {
	user_id: 111504,
	user_name: "Mock User",
	user_email: "mock@email.com",
	avatar_url: "https://testaccountforbr11-687900581993749557.myfreshworks.dev/api/v2/users/687900582272702780/image?variant=SMALL",
	show_nps_survey: false,
	language: "en",
	time_zone: "Chennai",
	time_format: "12h",
	scoped_privileges: {
		1: {
			0: ['manage_agents', 'manage_roles', 'view_agents', 'view_roles',  'delete_agent', 'manage_workspace', "view_contacts", "manage_scenario_automation_rules", "manage_dispatch_rules", "admin_tasks", "delete_contact", "manage_solutions", "manage_contacts", "manage_email_settings", "manage_account", "view_admin", "manage_canned_responses", "manage_supervisor_rules", "manage_configuration_settings", "manage_all_projects", "view_itil_advanced_reports", "view_department", "manage_department", "delete_department", "manage_change_lifecycle", "manage_ticket_templates", "manage_change_templates", "assume_contact_identity", "manage_closure_rules", "schedule_tickets", "manage_agent_availability", "edit_service_catalog", "delete_service_catalog"],
			1: [],
			2: [],
			3: []
		},
		2: {
			0: ["delete_topic", "edit_topic", "delete_solution", "view_solutions", "publish_solution", "manage_tickets", "forward_ticket", "edit_conversation", "edit_time_entries", "edit_ticket_properties", "edit_note", "reply_ticket", "manage_forums", "view_forums", "view_time_entries", "delete_ticket", "create_topic", "merge_or_split_ticket", "view_problems", "delete_problems", "view_changes", "delete_changes", "view_releases", "delete_releases", "view_ci", "manage_ci", "delete_ci", "delete_announcements", "manage_cost", "create_problems", "edit_problems", "create_changes", "edit_changes", "create_releases", "edit_releases", "create_announcements", "edit_announcements", "view_contracts", "manage_contracts", "delete_contracts", "view_projects", "manage_own_projects", "view_itil_advanced_reports"],
			1: [],
			2: [],
			3: []
		}
	},
	has_active_freshid: true,
	is_assumed_user: false,
	preferences: {
		shortcuts_enabled: true,
		shortcuts_mapping: [],
		notification_timestamp: null,
		starred_ticket_filters: [],
		starred_problem_filters: [],
		starred_change_filters: [],
		starred_task_filters: [],
		starred_onboarding_request_filters: [],
		starred_offboarding_request_filters: [],
		starred_alert_filters: [],
		theme_preference: 'light',
		ticket_ui_preference: 'table',
		per_page_count: 20
	},
	is_admin: true,
	is_agent: true,
	has_default_dashboard: true,
	is_accessibility_user: false,
	is_play_god: true,
	is_business_agent: false,
	is_onboarding_initiator: true,
	is_offboarding_initiator: true,
	business_calendar: {
		business_time_data: {
			working_hours: {
				1: {
					beginning_of_workday: "8:00 am",
					end_of_workday: "5:00 pm"
				},
				2: {
					beginning_of_workday: "8:00 am",
					end_of_workday: "5:00 pm"
				},
				3: {
					beginning_of_workday: "8:00 am",
					end_of_workday: "5:00 pm"
				},
				4: {
					beginning_of_workday: "8:00 am",
					end_of_workday: "5:00 pm"
				},
				5: {
					beginning_of_workday: "8:00 am",
					end_of_workday: "5:00 pm"
				}
			},
			weekdays: [1, 2, 3, 4, 5],
			fullweek: false
		},
		holiday_data: [["Jan 16", "Birthday of Martin Luther King Jr"], ["Feb 20", "Washington’s Birthday"], ["May 28", "Memorial Day"], ["Jul 04", "Independence Day"], ["Sep 03", "Labor Day"], ["Oct 08", "Columbus Day"], ["Nov 11", "Veterans Day"], ["Nov 22", "Thanksgiving Day"], ["Dec 25", "Christmas Day"], ["Jan 01", "New Year’s Day"]],
		is_default: true,
		name: "Default",
		time_zone: "Chennai",
		workspace_id: 2
	},
	rts_token: "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJDbGllbnRJZCI6ImZzdiIsIkNsaWVudEFjY291bnRJZCI6Ijc1MDAwMDk3OCIsIklzU2VydmVyIjoiMCIsIlVzZXJJZCI6IjExMTUwNCIsImV4cCI6MTcxNTU5NjgwMH0.hvj_KcA80zWcTF_8SJdVqFPunZvLzqh74mu2c_8rZ-c",
	privileged_groups: {},
	groups: [45586, 45587],
	scopes: ["tickets", "problems", "changes", "releases", "assets", "solutions", "contracts"],
	unaccessible_secret_groups: [],
	groups_with_manage_ticket_privilege: [],
	privileged_workspaces: {
		manage_agents: [1],
		manage_roles: [1],
		view_agents: [1],
		view_roles: [1],
		delete_agent: [1],
		manage_workspace: [1],
		view_contacts: [1],
		manage_scenario_automation_rules: [1],
		manage_dispatch_rules: [1],
		admin_tasks: [1],
		delete_contact: [1],
		manage_solutions: [1],
		manage_contacts: [1],
		manage_email_settings: [1],
		manage_account: [1],
		view_admin: [1],
		manage_canned_responses: [1],
		manage_supervisor_rules: [1],
		manage_configuration_settings: [1],
		manage_all_projects: [1],
		view_itil_advanced_reports: [1, 2],
		view_department: [1],
		manage_department: [1],
		delete_department: [1],
		manage_change_lifecycle: [1],
		manage_ticket_templates: [1],
		manage_change_templates: [1],
		assume_contact_identity: [1],
		manage_closure_rules: [1],
		schedule_tickets: [1],
		manage_agent_availability: [1],
		edit_service_catalog: [1],
		delete_service_catalog: [1],
		helpdesk_actions: [1, 2],
		delete_topic: [2],
		edit_topic: [2],
		delete_solution: [2],
		view_solutions: [2],
		publish_solution: [2],
		manage_tickets: [2],
		forward_ticket: [2],
		edit_conversation: [2],
		edit_time_entries: [2],
		edit_ticket_properties: [2],
		edit_note: [2],
		reply_ticket: [2],
		manage_forums: [2],
		view_forums: [2],
		view_time_entries: [2],
		delete_ticket: [2],
		create_topic: [2],
		merge_or_split_ticket: [2],
		view_problems: [2],
		delete_problems: [2],
		view_changes: [2],
		delete_changes: [2],
		view_releases: [2],
		delete_releases: [2],
		view_ci: [2],
		manage_ci: [2],
		delete_ci: [2],
		delete_announcements: [2],
		manage_cost: [2],
		create_problems: [2],
		edit_problems: [2],
		create_changes: [2],
		edit_changes: [2],
		create_releases: [2],
		edit_releases: [2],
		create_announcements: [2],
		edit_announcements: [2],
		view_contracts: [2],
		manage_contracts: [2],
		delete_contracts: [2],
		view_projects: [2],
		manage_own_projects: [2],
		manage_agents: [2]
	},
	permissible_scoped_modules: ["tickets", "problems", "changes", "releases", "assets", "solutions", "contracts"],
	unaccessible_workspace_ids: [],
	esm_scopes: ["all_tickets", "all_problems", "all_changes", "all_releases", "all_assets", "all_solutions", "all_contracts"],
	is_ws_play_god: true,
	groups_and_scope_with_view_change_privilege: {
		scope: {
			all: {
				ws: [2]
			}
		},
		groups: [45586, 45587]
	}
}

