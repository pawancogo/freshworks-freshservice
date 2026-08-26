import { ENTITY_TYPE } from './workload';

const IT_AGENT = 'IT Agent';
const BUSINESS_AGENT = 'Business Agent';
const ADMIN = 'Admin';

const ADMIN_SETTINGS = {
	CONTENTS: [
		{ content: 'fs.workload.admin_settings.content_1' },
		{ content: 'fs.workload.admin_settings.content_2' }
	],
	ROLES: [
		{ role: 'fs.workload.roles.manage_group_members_workload', tooltip: 'fs.workload.roles.manage_group_members_workload_hint' },
		{ role: 'fs.workload.roles.manage_project_members_workload', tooltip: 'fs.workload.roles.manage_project_members_workload_hint' }
	],
	ALLOCATION_LEVELS: [
		{
			id: 'low-workload',
			title: 'fs.workload.allocations.low_workload',
			tooltip: 'fs.workload.allocations.low_workload_tip',
			content: 'fs.workload.allocations.content',
			icon: 'yellow',
			editable: true,
			fields: {
				dd: 'allocationLevels.low_workload.inclusive',
				number: 'allocationLevels.low_workload.percentage'
			},
			choices: [
				{ id: 'false', label: 'fs.workload.allocations.levels.less_than' },
				{ id: 'true', label: 'fs.workload.allocations.levels.less_than_inclusive' }
			]
		},
		{
			id: 'high-workload',
			title: 'fs.workload.allocations.high_workload',
			tooltip: 'fs.workload.allocations.high_workload_tip',
			content: 'fs.workload.allocations.content',
			icon: 'red',
			editable: true,
			fields: {
				dd: 'allocationLevels.high_workload.inclusive',
				number: 'allocationLevels.high_workload.percentage'
			},
			choices: [
				{ id: 'false', label: 'fs.workload.allocations.levels.greater_than' },
				{ id: 'true', label: 'fs.workload.allocations.levels.greater_than_inclusive' }
			]
		},
		{
			id: 'optimal-workload',
			title: 'fs.workload.allocations.optimal_workload',
			tooltip: 'fs.workload.allocations.optimal_workload_tip',
			content: 'fs.workload.allocations.content',
			icon: 'blue',
			editable: false
		}
	],
	LINKS: {
		SOLUTION_ARTICLE: 'https://support.freshservice.com/a/solutions/articles/50000004723',
		VIDEO_LINK: 'https://www.youtube.com/embed/QUQc_s1dXyY'
	},
	TAB_MAPPING: [
		{
			heading: 'fs.workload.admin_settings.tab_heading_1',
			elementId: 'assigned-work-insight-container',
			tabClass: 'assigned-work-tab',
			carouselTitle: 'fs.workload.admin_settings.tab_heading_1',
			description: 'fs.workload.admin_settings.tab_description_1',
			illustration: '/a/assets/images/logos/workload_management/assigned_work.svg'
		},
		{
			heading: 'fs.workload.admin_settings.tab_heading_2',
			elementId: 'track-workload-insight-container',
			tabClass: 'track-workload-tab',
			carouselTitle: 'fs.workload.admin_settings.tab_heading_2',
			description: 'fs.workload.admin_settings.tab_description_2',
			illustration: '/a/assets/images/logos/workload_management/track_workload.svg'
		},
		{
			heading: 'fs.workload.admin_settings.tab_heading_3',
			elementId: 'balance-workload-insight-container',
			tabClass: 'balance-workload-tab',
			carouselTitle: 'fs.workload.admin_settings.tab_heading_3',
			description: 'fs.workload.admin_settings.tab_description_3',
			illustration: '/a/assets/images/logos/workload_management/balance_workload.svg'
		}
	],
	SIDE_NAV_MAPPING: [
		{
			title: 'fs.workload.admin_settings.admin_settings_section_title_1',
			name: 'planning_dates'
		},
		{
			title: 'fs.workload.admin_settings.admin_settings_section_title_2',
			name: 'workload_levels'
		},
		{
			title: 'fs.workload.admin_settings.admin_settings_section_title_3',
			name: 'roles_permissions'
		}
	],
	WLM_DISABLE_INFO_MAPPINGS: [
		{
			title: 'fs.workload.admin_settings.disable_popup_title_1',
			message: 'fs.workload.admin_settings.disable_popup_message_1'
		},
		{
			title: 'fs.workload.admin_settings.disable_popup_title_2',
			message: 'fs.workload.admin_settings.disable_popup_message_2'
		},
		{
			title: 'fs.workload.admin_settings.disable_popup_title_3',
			message: 'fs.workload.admin_settings.disable_popup_message_3'
		}
	]
}

const WORKLOAD_WORKFLOWS = [
	{
		label: 'fs.modules.tasks',
		value: ENTITY_TYPE.IT_TASK,
		plannedStartDateText: 'fs.workload.admin_planning_dates.set_planned_date_title_2'
	},
	{
		label: 'fs.modules.changes',
		value: ENTITY_TYPE.CHANGE,
		plannedStartDateText: 'fs.workload.admin_planning_dates.set_planned_date_title_2'
	},
	{
		label: 'fs.modules.releases',
		value: ENTITY_TYPE.RELEASE,
		plannedStartDateText: 'fs.workload.admin_planning_dates.set_planned_date_title_2'
	},
	{
		label: 'fs.modules.problems',
		value: ENTITY_TYPE.PROBLEM,
		plannedStartDateText: 'fs.workload.admin_planning_dates.set_planned_date_title_1'
	},
	{
		label: 'fs.modules.Tickets',
		value: ENTITY_TYPE.TICKET,
		plannedStartDateText: 'fs.workload.admin_planning_dates.set_planned_date_title_1'
	}
];


const getCreateWorkflowEndpoint = (module) => {
	return `/admin/${module}_automators/create-workload-workflow`;
}

const getUpdateWorkflowEndpoint = (module, id, workspaceId) => {
	let path = workspaceId ? `/ws/${workspaceId}/admin` : '/admin'
	return `${path}/${module}_automators/${id}/activate_deactivate`;
}

const TCPR_MODULES = ['ticket', 'change', 'problem', 'release'];

const ITIL_MODULES_MAPPING = {
	ticket: 'fs.modules.Tickets',
	task: 'fs.modules.tasks',
	change: 'fs.modules.changes',
	release: 'fs.modules.releases',
	problem: 'fs.modules.problems',
}

const TASK_TCPR_MAPPING = {
	ticket: 1,
	problem: 2,
	change: 3,
	release: 4,
}

export {
	IT_AGENT,
	TCPR_MODULES,
	ADMIN_SETTINGS,
	BUSINESS_AGENT,
	ADMIN,
	TASK_TCPR_MAPPING,
	WORKLOAD_WORKFLOWS,
	ITIL_MODULES_MAPPING,
	getCreateWorkflowEndpoint,
	getUpdateWorkflowEndpoint
}
