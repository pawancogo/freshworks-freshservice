import { WIDGET_ID_BY_NAME, SUMMARY } from 'freshservice/constants/widgets-sidebar/changes/details';

const LIFECYCLE_FOR_CHANGE_TYPE_URL = `ws/{workspaceId}/change-management/matching-lifecycle-info?change_type={change_type}`;
const NON_FORM_MANDATORY_ITEMS = ['itil_tasks::status', 'approval_status'];
const CAB_APPROVAL_LOCK_CONFIG = -5;
const DESCRIPTION = 'description';
const MAINTENANCE_WINDOW = 'change_window';
const MAINTENANCE_WINDOW_ID = 'change_window_id';

const LC_VERSUS_FORM_SCHEMA_FIELD_NAME_MAPPING = {
	change: {
		owner_id: 'responder_id',
		group: 'group_id',
		agent: 'responder_id',
		department: 'department_id',
		requester: 'requester_id',
		change_window: 'change_window_id'
	}
};

const EDIT_FORM_LIFECYCLE_FIELDS = {
	change: ['subject', 'requester_id', 'department_id', 'description'],
};

const PROPERTY_FORM_SCHEMA_EDIT_FORM_SCHEMA_MAPPING = {
	change: {
		requester_id: 'requesterId',
		department_id: 'departmentId',
	},
};

const LC_LOCKED_FIELDS_RESTRICTED_ACTIONS = [
	'enable',
	'mandate',
	'populate',
	'remove',
	'setValue',
];
const LC_MANDATED_FIELDS_RESTRICTED_ACTIONS = ['unmandate', 'hide', 'disable'];

const LIFECYCLE_SUPPORTED_MODULES = ['change'];

const TASKS = 'tasks';
const APPROVALS = 'approvals';
const DETAILS = 'details';

const LIFECYCLE_AND_TAB = {
	'itil_tasks::status': TASKS,
	approval_status: APPROVALS,
	planning_fields: DETAILS,
};

const LIFECYCLE_AND_WIDGET = {
	change_window: WIDGET_ID_BY_NAME[SUMMARY],
};

const LIFECYCLE_ERROR_MESSAGE_NAV_KEYS = [
	'approval_status',
	'itil_tasks::status',
	'planning_fields',
	'change_window',
];

const LC_ATTACHMENT_STATE = {
	hidden: true,
	editable: false,
	required: false,
	name: 'attachments'
}
// Used in places where BR checks CLC conflict and updates its states accordingly, to keep the CLC state intact.
const BR_STATES_BY_LC = { editable: false, required: true };

export {
	LIFECYCLE_FOR_CHANGE_TYPE_URL,
	NON_FORM_MANDATORY_ITEMS,
	CAB_APPROVAL_LOCK_CONFIG,
	DESCRIPTION,
	MAINTENANCE_WINDOW,
	MAINTENANCE_WINDOW_ID,
	LC_VERSUS_FORM_SCHEMA_FIELD_NAME_MAPPING,
	PROPERTY_FORM_SCHEMA_EDIT_FORM_SCHEMA_MAPPING,
	EDIT_FORM_LIFECYCLE_FIELDS,
	LC_LOCKED_FIELDS_RESTRICTED_ACTIONS,
	LC_MANDATED_FIELDS_RESTRICTED_ACTIONS,
	LIFECYCLE_SUPPORTED_MODULES,
	LIFECYCLE_AND_TAB,
	LIFECYCLE_AND_WIDGET,
	LIFECYCLE_ERROR_MESSAGE_NAV_KEYS,
	LC_ATTACHMENT_STATE,
	BR_STATES_BY_LC,
};
