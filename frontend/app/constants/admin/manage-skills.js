import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';
export const MIN_SEARCH_LENGTH = 3;

export const SKILL_FILTER_OPTIONS = [
	{ label: 'fs.assignment_policies.manage_skills.filter_options.all', value: 'all' },
	{ label: 'fs.assignment_policies.manage_skills.filter_options.issues', value: 'issue' },
	{ label: 'fs.assignment_policies.manage_skills.filter_options.requests', value: 'request' },
	{ label: 'fs.assignment_policies.manage_skills.filter_options.alerts', value: 'alert' },
	{ label: 'fs.assignment_policies.manage_skills.filter_options.notifications', value: 'notification' },
	{ label: 'fs.assignment_policies.manage_skills.filter_options.others', value: 'others' }
];

export const PROFICIENCY_LEVELS = [
	{ label: 'fs.assignment_policies.manage_skills.proficiency_levels.beginner', value: 1, badgeClass: "ember-badge-warning" },
	{ label: 'fs.assignment_policies.manage_skills.proficiency_levels.intermediate', value: 2, badgeClass: "ember-badge-info" },
	{ label: 'fs.assignment_policies.manage_skills.proficiency_levels.expert', value: 3, badgeClass: "ember-badge-success" },
];

export const getAgentSkillsTableHeaders = (permissions) => {
	const AGENT_SKILLS_TABLE_HEADERS = [
		{
			id: 'skill',
			name: 'skill',
			position: 1,
			label: 'fs.assignment_policies.manage_skills.agent_skills_table_headers.skill',
			key: 'skill',
			selected: true,
			visible: true,
		},
		{
			id: 'proficiency_level',
			name: 'proficiency',
			position: 2,
			label: 'fs.assignment_policies.manage_skills.agent_skills_table_headers.proficiency',
			key: 'proficiency',
			selected: true,
			visible: true
		},
		{
			id: 'status',
			name: 'status',
			position: 3,
			label: 'fs.assignment_policies.manage_skills.agent_skills_table_headers.status',
			key: 'enable',
			selected: true,
			visible: true
		},
		{
			id: 'row_action',
			name: 'row_action',
			position: 4,
			key: 'row_action',
			selected: true,
			visible: permissions.canEdit
		}
	];
	return AGENT_SKILLS_TABLE_HEADERS.filter((header) => header.visible);
}

export const AGENT_SKILLS_TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	TABLE_COLUMN_WIDTHS: {
		skill: 384,
		proficiency_level: 160,
		status: 80,
		row_action: 80,
	},
	CELL_COMPONENTS_MAP: {
		skill: 'admin/manage-skills/table-cell/skill',
		proficiency: 'admin/manage-skills/table-cell/proficiency-level',
		status: 'admin/manage-skills/table-cell/skill-status',
		row_action: 'admin/manage-skills/table-cell/skill-row-action',
	}
}

export const SKILL_ENABLE_PROFICIENCY_UPDATE_TYPE = {
	MANUAL: "MANUAL",
	AUTO: "FS_SUGGESTED"
}

export const SKILL_ENABLE_DEFAULT_PROFICIENCY_UPDATE_CONFIG= {
	updateType: SKILL_ENABLE_PROFICIENCY_UPDATE_TYPE.MANUAL,
	proficiency: 1
}

export const AGENT_LIST_TABLE_HEADERS = [
  {
    ...DEFAULT_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
    position: 0
  },
  {
    id: 'agent_info',
    name: 'agent_info',
    position: 1,
    label: 'fs.modules.Agent', 
    selected: true,
  },
  {
    id: 'skill_count',
    name: 'skill_count',
    position: 2,
    label: 'fs.assignment_policies.manage_skills.agent_list_table_headers.skill_count',
    selected: true,
  }
];

export const AGENT_LIST_TABLE_CONFIG = {
	...DEFAULT_TABLE_CONFIG,
	TABLE_COLUMN_WIDTHS: {
		agent_info: 362,
		skill_count: 134,
	},
	CELL_COMPONENTS_MAP: {
		agent_info: 'admin/manage-skills/table-cell/agent-details',
		skill_count: 'admin/manage-skills/table-cell/skill-count-cell'
	}
}

export const BULK_ASSOC_SKILL_TYPES = [
	{
		type: 'expert',
		proficiency: 3,
		labelKey: 'fs.assignment_policies.manage_skills.expert_skills',
		selectedProperty: 'selectedExpertSkills',
		icon: 'expert'
	},
	{
		type: 'intermediate',
		proficiency: 2,
		labelKey: 'fs.assignment_policies.manage_skills.intermediate_skills',
		selectedProperty: 'selectedIntermediateSkills',
		icon: 'intermediate'
	},
	{
		type: 'beginner',
		proficiency: 1,
		labelKey: 'fs.assignment_policies.manage_skills.beginner_skills',
		selectedProperty: 'selectedBeginnerSkills',
		icon: 'beginner'
	}
];

export const getFilterFieldsSchema = (intl, workSchedules = []) => {
	return {
		fields: [
			{
				name: "agent_group_id",
				label: intl.t('fs.common.group'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: '/api/_/search/autocomplete/agent_groups',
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
				label: intl.t('fs.common.department'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: '/api/_/search/autocomplete/departments',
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
				label: intl.t('fs.common.location'),
				inputType: 'auto-complete',
				optionTargetPath: 'results',
				optionLabelPath: 'value',
				placeholder: intl.t('fs.common.search'),
				link: '/api/_/search/autocomplete/locations',
				fieldOptions: {
					multiple: true,
					allowClear: true
				},
				renderInPlace: true,
				fieldType: "location_id",
				editable: true,
				disableCamelize: true
			}
		],
	};
};

export const MAX_SKILLS_LIMIT = 300;
export const DEBOUNCE_TIMEOUT = 300;
export const PER_PAGE = 30;

export const PROFICIENCY = {
    EXPERT: 3,
    INTERMEDIATE: 2,
    BEGINNER: 1
};

export const DIALOG_TYPE = {
	SKILL_DISSOCIATE: 'dissociate',
	SKILL_ENABLE: 'enable',
	SKILL_ASSOCIATE: 'associate'
}
