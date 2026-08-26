import { deepCloneNestedObjectWithFunctions } from "freshservice/utils/common";

const ANALYTICS_PERMISSIONS = [{
		dom_type: "check_box",
		id: "analytics_view_tickets",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_tickets",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_tickets"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_problems",
		feature: "itil_modules",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_problems",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_problems"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_changes",
		feature: "itil_modules",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_changes",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_changes"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_releases",
		feature: "itil_modules",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_releases",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_releases"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_assets",
		validate: ({ currentAccount }) => currentAccount.isAssetManagementEnabled,
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_assets",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_assets"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_tasks",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_tasks",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_tasks"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_timesheets",
		feature: "timesheets",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_timesheets",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_timesheets"
			}]
		}]
	},
	{
		dom_type: "check_box",
		id: "analytics_view_alerts",
		feature: "alert_management",
		class: "nested",
		children: [{
			dom_type: "check_box",
			id: "analytics_edit_alerts",
			class: "nested",
			children: [{
				dom_type: "check_box",
				id: "analytics_manage_alerts"
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_contracts',
		feature: 'contract',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_contracts',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_contracts'
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_purchase_orders',
		feature: 'purchase_order',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_purchase_orders',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_purchase_orders'
			}]
		}]
	},
	{
		dom_type: 'check_box',
		id: 'analytics_view_software',
		validate: ({ currentAccount }) => currentAccount.isSamEnabled,
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_edit_software',
			class: 'nested',
			children: [{
				dom_type: 'check_box',
				id: 'analytics_manage_software'
			}]
		}]
	}
];

const ONBOARDING_REQUESTS_PERMISSIONS = {
	dom_type: 'check_box',
	id: 'analytics_view_onboarding_requests',
	feature: 'employee_onboarding',
	class: 'nested',
	children: [{
		dom_type: 'check_box',
		id: 'analytics_edit_onboarding_requests',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_manage_onboarding_requests'
		}]
	}]
};

const OFFBOARDING_REQUESTS_PERMISSIONS = {
	dom_type: 'check_box',
	id: 'analytics_view_offboarding_requests',
	feature: 'offboarding',
	class: 'nested',
	children: [{
		dom_type: 'check_box',
		id: 'analytics_edit_offboarding_requests',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_manage_offboarding_requests'
		}]
	}]
};

const JOURNEY_REQUESTS_PERMISSIONS = {
	dom_type: 'check_box',
	id: 'analytics_view_journey_requests',
	feature: 'journeys',
	class: 'nested',
	children: [{
		dom_type: 'check_box',
		id: 'analytics_edit_journey_requests',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_manage_journey_requests'
		}]
	}]
};

const SHM_REPORT_PERMISSION = {
	dom_type: 'check_box',
	id: 'analytics_view_services',
	class: 'nested',
	feature: 'service_awareness',
	children: [{
		dom_type: 'check_box',
		id: 'analytics_edit_services',
		class: 'nested',
		children: [{
			dom_type: 'check_box',
			id: 'analytics_manage_services'
		}]
	}]
}

const REPORT = {
	id: "reports",
	children: [],
	conditionalPermissions: (permission, account) => {
		// DEEP CLONING OBJECT TO PREVENT CONSTANT VARIABLE MUTATION
		let ANALYTICS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(ANALYTICS_PERMISSIONS);
		let SHM_REPORT_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(SHM_REPORT_PERMISSION);
		let OFFBOARDING_REQUESTS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(OFFBOARDING_REQUESTS_PERMISSIONS)
		let ONBOARDING_REQUESTS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(ONBOARDING_REQUESTS_PERMISSIONS)

		if (account.hasFeature("access_default_reports")) {
			permission.children.push({
				dom_type: "check_box",
				id: "view_default_ticket_reports"
			});
		}
		if (account.hasFeature("view_roles_page")) {
			permission.children = [ ...permission.children, ...ANALYTICS_PERMISSIONS_CLONE ];
			if (account.hasFeature("service_awareness") && account.isShmReportsEnabled) {
				permission.children.push(SHM_REPORT_PERMISSIONS_CLONE);
			}
			permission.children.push(ONBOARDING_REQUESTS_PERMISSIONS_CLONE);
			permission.children.push(OFFBOARDING_REQUESTS_PERMISSIONS_CLONE);
			if (account.hasFeature("journeys")) {
				let JOURNEY_REQUESTS_PERMISSIONS_CLONE = deepCloneNestedObjectWithFunctions(JOURNEY_REQUESTS_PERMISSIONS);
				permission.children.push(JOURNEY_REQUESTS_PERMISSIONS_CLONE);
			}
		}
		if (account.hasFeature("access_default_reports")) {
			permission.children.push({
				dom_type: "check_box",
				id: "view_itil_change_custom_reports",
				class: "nested",
				feature: "itil_custom_reporting",
				children: [{
						dom_type: "check_box",
						id: "manage_itil_change_custom_reports"
					},
					{
						dom_type: "check_box",
						id: "delete_itil_change_custom_reports"
					}
				]
			});
			permission.children.push({
				dom_type: "check_box",
				id: "view_cmdb_custom_reports",
				class: "nested",
				feature: "cmdb_custom_reporting",
				children: [{
						dom_type: "check_box",
						id: "manage_cmdb_custom_reports"
					},
					{
						dom_type: "check_box",
						id: "delete_cmdb_custom_reports"
					}
				]
			});
			permission.children.push({
				dom_type: "check_box",
				id: "view_ticket_custom_reports",
				class: "nested",
				feature: "ticket_custom_reporting",
				children: [{
						dom_type: "check_box",
						id: "manage_ticket_custom_reports"
					},
					{
						dom_type: "check_box",
						id: "delete_ticket_custom_reports"
					}
				]
			});
		}
		if (account.hasTempFeature('csat_survey_serv')) {
			permission.children.push({
				dom_type: "check_box",
				id: "analytics_view_survey_responses",
				class: "nested",
				children: [
					{
						dom_type: "check_box",
						id: "analytics_edit_survey_responses",
						class: "nested",
						children: [
							{
								dom_type: "check_box",
								id: "analytics_manage_survey_responses"
							}
						]
					}
				]
			});
		} else {
			const index = permission.children.findIndex(element => element.id === 'analytics_view_tickets');
			permission.children.splice(index, 1, {
				dom_type: "check_box",
				id: "analytics_view_tickets",
				class: "nested",
				has_hidden: true,
				children: [
					{
						dom_type: "hidden",
						id: "analytics_view_survey_responses"
					},
					{
						dom_type: "check_box",
						id: "analytics_edit_tickets",
						class: "nested",
						has_hidden: true,
						children: [
							{
								dom_type: "hidden",
								id: "analytics_edit_survey_responses"
							},
							{
								dom_type: "check_box",
								id: "analytics_manage_tickets",
								class: "nested",
								has_hidden: true,
								children: [
									{
										dom_type: "hidden",
										id: "analytics_manage_survey_responses"
									}
								]
							}
						]
					}
				]
			});
		}
		if(account.hasFreddyConfig('freddy_insights_feature')) {
			const analyticViewTicket = permission.children.find(element => element.id === 'analytics_view_tickets');
			analyticViewTicket.info_message = true;
		}

		permission.children.push({
			dom_type: "check_box",
			id: "view_manage_project_task_reports",
			feature: "fr_project"
		});
	}
};

export {
	REPORT
}
