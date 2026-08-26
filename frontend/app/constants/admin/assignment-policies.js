import { TABLE_CONFIG } from 'freshservice/constants/module-table';
import ENV from 'freshservice/config/environment';

const getManageSettingsOptions = (currentAccount, currentUser) => {
		const MANAGE_SETTINGS = [
				{
					name: 'fs.assignment_policies.work_schedules',
					key: 'work_schedule',
					apiKey: '',
					modal_title: 'fs.assignment_policies.manage_settings.manage_ws',
					iconClass: 'work-schedule',
					hasAccess: currentUser.hasAbility('manage_agent_workschedule', currentAccount.currentWorkspaceId)
				},
				{
					name: 'fs.assignment_policies.load',
					key: 'load',
					apiKey: '',
					modal_title: 'fs.assignment_policies.manage_settings.manage_load',
					iconClass: 'load',
					hasAccess: currentUser.hasAbility('manage_agent_load', currentAccount.currentWorkspaceId)
				},
				{
					key: 'skills',
					name: 'fs.assignment_policies.skills',
					hasAccess: currentAccount.isAgentSkillDataConfigured && currentUser.hasAbility('manage_agent_skills', currentAccount.currentWorkspaceId),
					iconClass: 'skills'
				}
			];
		return MANAGE_SETTINGS.filter(setting => setting.hasAccess);
};

const getAgentAssignmentSettings = (toggleState, canShowSkillSetting) => {
	const settingsConfig = [
		{
			id: 'load',
			valuePath: 'loadActive',
			name: 'fs.assignment_policies.load',
			desc: 'fs.assignment_policies.load_desc',
			canView: true,
			class: 'load-toggle',
			reorder_aria_label_key: 'fs.assignment_policies.reorder_load',
		},
		{
			id: 'skill',
			valuePath: 'skillActive',
			name: 'fs.assignment_policies.skill',
			desc: 'fs.assignment_policies.skill_desc',
			canView: canShowSkillSetting,
			class: 'skill-toggle',
			reorder_aria_label_key: 'fs.assignment_policies.reorder_skill',
			component: 'admin/assignment-policies/setting-components/skill-setting'
		}
	];

	return settingsConfig
		.filter(setting => setting.canView)
		.map(setting => ({
			...setting,
			value: toggleState[setting.valuePath]
		}));
};

const FREDDY_AGENT_SKILL_STATES = {
	COMPLETED		:	'COMPLETED',
	IN_PROGRESS		:	'IN_PROGRESS',
	NOT_ELIGIBLE	:	'NOT_ELIGIBLE'
};

const SKILL_BANNER_MESSAGE = {
	IN_PROGRESS				:	'fs.assignment_policies.skill_banner.identifying_skills',
	NOT_ELIGIBLE			:	'fs.assignment_policies.skill_banner.no_enough_tickets',
	GLOBAL_ADMIN			:	'fs.assignment_policies.skill_banner.freddy_setting_turned_off',
	OTHER					:	'fs.assignment_policies.skill_banner.no_global_permission',
	NOT_ELIGIBLE_ADMIN_PAGE	:	'freddy_configs.skills.no_enough_tickets'
}

const ASSIGNMENT_SCORE_DISTRIBUTION = {
    ORDER_BASED_SCORES: [70, 30],
    SINGLE_SETTING_SCORE: 100,
    DEFAULT_SCORE: 0
};

const getSettingsTableColumns = (type, intl) => {
	const columns = [
		TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
		{
			name: 'name',
			valuePath: 'name',
			label: intl.t('fs.common.agent'),
			position: 2,
			nested: null,
			hidden: false,
			isResizable: false,
			isSortable: false,
			sortKey: 'status',
			width: type === 'load' ? 300 : 260,
			cellComponent:
				'admin/assignment-policies/manage-settings/table-components/agent-component',
			headerCellClassNames: 'cell_default_name_header',
			cellClassNames: 'cell_default_name_item',
		},
	];

	if (type === 'load') {
		columns.push({
			name: 'load_limit',
			valuePath: 'load_limit',
			label: intl.t('fs.assignment_policies.manage_settings.number_of_tickets'),
			position: 3,
			nested: null,
			hidden: false,
			isResizable: false,
			isSortable: false,
			sortKey: 'status',
			width: 184,
			cellComponent:
				'admin/assignment-policies/manage-settings/table-components/load-input-component',
			headerCellClassNames: 'cell_default_load_header',
			cellClassNames: 'cell_default_load_item',
		});
	}

	if (type === 'work_schedule') {
		columns.push({
			name: 'work_schedule_id',
			valuePath: 'work_schedule_id',
			label: intl.t('fs.assignment_policies.work_schedule'),
			position: 3,
			nested: null,
			hidden: false,
			isResizable: false,
			isSortable: false,
			sortKey: 'status',
			width: 224,
			cellComponent:
				'admin/assignment-policies/manage-settings/table-components/ws-component',
			headerCellClassNames: 'cell_default_ws_header',
			cellClassNames: 'cell_default_ws_item',
		});
	}

	return columns;
};

const getFilterFieldsSchema = (intl, workspaceId) => {
	return {
		fields: [
			{
				name: "agent_group_id",
				label: intl.t('fs.common.groups'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: (ENV.environment === 'development' ? ENV.APP.hostURL : '') + `/api/_/search/autocomplete/agent_groups?workspace_id=${workspaceId}`,
				fieldOptions: {
					multiple: true,
					allowClear: true
				},
				renderInPlace: true,
				fieldType: "default_group",
				editable: true,
				disableCamelize: true
			},
			{
				name: "department_id",
				label: intl.t('fs.common.departments'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: (ENV.environment === 'development' ? ENV.APP.hostURL : '') + '/api/_/search/autocomplete/departments',
				fieldOptions: {
					multiple: true,
					allowClear: true
				},
				renderInPlace: true,
				fieldType: "default_department",
				editable: true,
				disableCamelize: true
			},
			{
				name: "location_id",
				label: intl.t('fs.common.locations'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: (ENV.environment === 'development' ? ENV.APP.hostURL : '') + '/api/_/search/autocomplete/locations',
				fieldOptions: {
					multiple: true,
					allowClear: true
				},
				renderInPlace: true,
				editable: true,
				disableCamelize: true,
				fieldClasses: 'hide'
			}
		],
	};
};

const LEARN_MORE_LINK = 'https://support.freshservice.com/support/solutions/articles/50000011530-intelligent-ticket-assignment-based-on-work-schedule-skills-and-load';
const LEARN_MORE_SKILL_SETTING = 'https://support.freshservice.com/support/solutions/articles/50000011530-optimise-ticket-assignment-with-ticket-assignment-policies';
const SETTINGS_MAP = {
	workSchedule: 'work_schedule',
	load: 'load'
}

const PREVIEW_RULE_CONFIGS = {
	work_schedule_agents: {
		id: 'work_schedule_agents',
		canViewDetails: false,
		componentPath: 'admin/assignment-policies/preview/rule-executor/rules/work-schedule-agents'
	},
	workspace_all_agents: {
		id: 'workspace_all_agents',
		canViewDetails: false,
		componentPath: 'admin/assignment-policies/preview/rule-executor/rules/workspace-agents'
	},
	load: {
		id: 'load',
		canViewDetails: true,
		componentPath: 'admin/assignment-policies/preview/rule-executor/rules/load'
	},
	skill: {
		id: 'skill',
		canViewDetails: true,
		componentPath: 'admin/assignment-policies/preview/rule-executor/rules/skill'
	}
};

const PREVIEW_RULE_RESULT_ICONS_MAP = {
	loading: {
		icon: 'loader-blue',
		iconClass: 'size-16 ember-loader',
	},
	no_match_found: {
		icon: 'approval-rejected',
		iconClass: 'size-16'
	},
	available_count: {
		icon: 'approval-accepted',
		iconClass: 'size-16'
	}
}


const INTRO_LINK = {
	video: 'https://fast.wistia.com/embed/iframe/kbgd0ccyoc?rel=0&autoplay=1',
	image: '/a/assets/images/assignment-policies/intro-video-placeholder.svg'
};

export { getManageSettingsOptions, getAgentAssignmentSettings, LEARN_MORE_LINK, ASSIGNMENT_SCORE_DISTRIBUTION, SETTINGS_MAP, SKILL_BANNER_MESSAGE, FREDDY_AGENT_SKILL_STATES, getSettingsTableColumns, getFilterFieldsSchema, INTRO_LINK, PREVIEW_RULE_CONFIGS, PREVIEW_RULE_RESULT_ICONS_MAP, LEARN_MORE_SKILL_SETTING };

