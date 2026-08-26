import { PROBLEM_STATUS_ID_BY_VALUE } from 'freshservice/constants/problems/common';
import { CHANGE_STATUS_ID_BY_VALUE } from 'freshservice/constants/changes/common';
import { RELEASE_STATUS_ID_BY_VALUE } from 'freshservice/constants/releases/common';

const DELETE = 'delete';
const DELETE_MULTIPLE = 'delete-multiple';

const DEBOUNCE_DELAY = 500;
const SERVICE_CMDB_TYPE = 'service';
const SERVICE_ENTITY_CONFIG = {
	ticket: {
		id: 'ticketId',
		type: 'asset_type',
		requestId: 'cmdb_req_id'
	},
	change: {
		id: 'changeId',
		type: 'cmdb_request_type',
		requestId: 'cmdb_request_id'
	}
}

const getImpactTypes = (intl) => ({
	1: intl.t('fs.common.low'),
	2: intl.t('fs.common.medium'),
	3: intl.t('fs.common.high')
});

const PCR_CONFIRMATION_MODAL_CONFIGS = (module) => {
	return {
		delete: {
			title: 'fs.tcpr_common.details.quick_actions.delete_module_title',
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: 'fs.tcpr_common.details.quick_actions.delete_module'
		},
		'delete-multiple': {
			title:  `fs.${module}.bulk_actions.delete_entities_title`,
			submitText: 'fs.common.delete',
			submitButtonClass: 'btn-danger',
			content: `fs.${module}.bulk_actions.delete_entities`
		}
	}
}

const MODULE_CLOSE_CONFIG = {
	'problem': {
		statusValue: PROBLEM_STATUS_ID_BY_VALUE.CLOSED,
		successMessage: 'fs.problems.details.close_success_message'
	},
	'change': {
		statusValue: CHANGE_STATUS_ID_BY_VALUE.CLOSED,
		successMessage: 'fs.changes.details.close_success_message',
		triggerMandateFields: true
	},
	'release': {
		statusValue: RELEASE_STATUS_ID_BY_VALUE.COMPLETED,
		successMessage: 'fs.releases.details.close_success_message'
	}
}

const COMMON_FIELD_TYPES_MAP = {
	default_workspace: 'power-select-field',
	default_requester: 'auto-complete',
	default_status: 'power-select-field',
	default_source: 'power-select-field',
	default_urgency: 'power-select-field',
	default_impact: 'power-select-field',
	default_priority: 'power-select-field',
	default_group: 'power-select-field',
	default_agent: 'power-select-field',
	default_department: 'power-select-field',
	default_category: 'power-select-dependent-field',

	nested_field: 'power-select-dependent-field',
	default_fr_due_by: 'checkbox-group',
	default_description: 'textarea-field',
	default_subject: 'text-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',

	custom_dropdown: 'power-select-field',
	custom_multi_select_dropdown: 'multi-select-dropdown-field',
	custom_text: 'text-field',
	custom_paragraph: 'textarea-field',
	custom_checkbox: 'checkbox-field',
	custom_date: 'date-time-field',
	custom_number: 'number-field',
	custom_decimal: 'text-field',
	custom_content: 'static-rich-text-field',
	custom_lookup: 'auto-complete',
	custom_multi_lookup: 'auto-complete'
};

export {
	DELETE,
	DELETE_MULTIPLE,
	PCR_CONFIRMATION_MODAL_CONFIGS,
	MODULE_CLOSE_CONFIG,
	COMMON_FIELD_TYPES_MAP,
	DEBOUNCE_DELAY,
	SERVICE_CMDB_TYPE,
	SERVICE_ENTITY_CONFIG,
	getImpactTypes
}
