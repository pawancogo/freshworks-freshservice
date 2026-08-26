import ENV from 'freshservice/config/environment';
import { groupOptionsByWorkspace } from 'freshservice/utils/workspace';

const PER_PAGE = 300;

const VISIBILITY_OPTIONS = [{
		id: '1',
		label: 'fs.common.all'
	},
	{
		id: '2',
		label: 'fs.common.logged_in_users'
	},
	{
		id: '3',
		label: 'fs.common.agents'
	},
	{
		id: '4',
		label: `fs.common.departments${ENV.APP.mspEnabled ? '_msp': ''}`
	},
	{
		id: '5',
		label: 'fs.common.agent_groups'
	},
	{
		id: '6',
		label: `fs.common.requester_groups${ENV.APP.mspEnabled ? '_msp': ''}`
	}
];

const ESM_VISIBILITY_OPTIONS = [
	{ id: '1', label: 'fs.common.all_users' },
	{ id: '2', label: 'fs.common.logged_in_users' },
	{ id: '3', label: 'fs.common.all_agents' },
	{ id: '7', label: 'fs.common.agent_specific_workspaces' },
	{ id: '4', label: `fs.common.departments${ENV.APP.mspEnabled ? '_msp': ''}` },
	{ id: '5', label: 'fs.common.agent_groups' },
	{ id: '6', label: `fs.common.requester_groups${ENV.APP.mspEnabled ? '_msp': ''}` }
];

const MSP_VISIBILITY_OPTIONS = [
	{ id: '1', label: 'fs.common.all_users' },
	{ id: '2', label: 'fs.common.logged_in_users' },
	{ id: '3', label: 'fs.common.all_agents' },
	{ id: '5', label: 'fs.common.agent_groups' },
	{ id: '6', label: 'fs.common.requester_groups_msp' }
];

const FOLDER_VISIBILITY_KEY_VALUE_PAIRS = {
	'1': 'fs.common.all',
	'2': 'fs.common.logged_in_users',
	'3': 'fs.common.agents',
	'4': `fs.common.departments${ENV.APP.mspEnabled ? '_msp': ''}`,
	'5': 'fs.common.agent_groups',
	'6': `fs.common.requester_groups${ENV.APP.mspEnabled ? '_msp': ''}`,
	'7': 'fs.common.agent_specific_workspaces'
};

const VISIBILITY_KEYS = {
	1: ['department_ids', 'requester_group_ids', 'group_ids', 'workspace_ids'],
	2: ['department_ids', 'requester_group_ids', 'group_ids', 'workspace_ids'],
	3: ['department_ids', 'requester_group_ids', 'group_ids', 'workspace_ids'],
	4: ['requester_group_ids', 'group_ids', 'workspace_ids'],
	5: ['department_ids', 'requester_group_ids', 'workspace_ids'],
	6: ['department_ids', 'group_ids', 'workspace_ids'],
	7: ['department_ids', 'requester_group_ids', 'group_ids']
};

const VISIBILITY_OPTION_FIELD_MAP = {
	allUsers: '1',
	departmentIds: '4',
	groupIds: '5',
	requesterGroupIds: '6',
	workspaceIds: '7'
};

const PORTAL_VISIBILITY_OPTION = [{
		id: 'all',
		label: 'fs.solutions.folder.portal.all_mapped_portals'
	}, {
		id: 'specific',
		label: 'fs.solutions.folder.portal.specific_portals'
	}
];

const CLIENTS_AUTOCOMPLETE_SCHEMA = {
	link: '/search/autocomplete/workspaces',
	label: 'fs.common.Clients',
	placeholder: 'fs.common.select_clients',
	optionLabelPath: 'name',
	optionTargetPath: 'results',
	renderInPlace: true,
	required: true,
	fieldOptions: {
		componentPath: 'form-fields/autocomplete-control-model',
		optionsComponent: 'ui-components/dropdown/workspace/select-option',
		selectedItemComponent: 'ui-components/dropdown/with-workspace-inactive-state/selected-option',
		multiple: true,
		creatable: false
	},
	fieldClasses: 'folder-clients-autocomplete'
}

const APPLICABLE_TO_VALUES_MAP = {
	ALL: '1',
	SPECIFIC: '2'
};

const APPLICABLE_TO_OPTIONS = [
	{ id: APPLICABLE_TO_VALUES_MAP.ALL, value: 'fs.solutions.folder.form.applicable_to_options.all' },
	{ id: APPLICABLE_TO_VALUES_MAP.SPECIFIC, value: 'fs.solutions.folder.form.applicable_to_options.specific' }
];

const APPROVAL_TYPES = [
	{ id: "1", value: 'fs.common.approval.config.all_approvers' },
	{ id: "4", value: 'fs.common.approval.config.any_approver' }
];

const CATEGORY_LIST_URL = (associateWorkspace) => {
	return `/api/_/solutions/categories?per_page=${PER_PAGE}${associateWorkspace ? '&associate_workspace=true' : ''}`
};

const FOLDER_PROPERTIES = (associateWorkspace) => {
	let fieldOptions = { skipOptions: { default_category: true } };

	if (associateWorkspace) {
		fieldOptions['hasGroupOptions'] = true;
		fieldOptions['overrideChoices'] = groupOptionsByWorkspace;
	}

	return {
		isMSP: ENV.APP.mspEnabled,
		hostURL: ENV.environment === 'test' ? '' : ENV.APP.hostURL,
		fieldOptions,
		schema: {
			link: `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}${CATEGORY_LIST_URL(associateWorkspace)}`
		}
	}
};

const FOLDER_FIELDS = ['department_ids', 'group_ids', 'requester_group_ids', 'manage_by_group_ids'];
const FOLDER_VISIBILITY_FIELDS = ['department_ids', 'group_ids', 'requester_group_ids', 'workspace_ids'];
const ACL_KEYS = ['visibility', 'approval_settings', 'group_ids', 'manage_by_group_ids', 'requester_group_ids', 'department_ids', 'workspace_ids', 'portal_ids', 'portal_access_mode'];

export {
	VISIBILITY_KEYS,
	FOLDER_VISIBILITY_KEY_VALUE_PAIRS,
	VISIBILITY_OPTIONS,
	APPROVAL_TYPES,
	FOLDER_PROPERTIES,
	FOLDER_FIELDS,
	FOLDER_VISIBILITY_FIELDS,
	ESM_VISIBILITY_OPTIONS,
	MSP_VISIBILITY_OPTIONS,
	APPLICABLE_TO_OPTIONS,
	APPLICABLE_TO_VALUES_MAP,
	CLIENTS_AUTOCOMPLETE_SCHEMA,
	VISIBILITY_OPTION_FIELD_MAP,
	CATEGORY_LIST_URL,
	ACL_KEYS,
	PORTAL_VISIBILITY_OPTION
};
