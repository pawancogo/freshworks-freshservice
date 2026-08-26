const DEFAULT_PLANNING_FIELDS = ['change_reason', 'change_impact', 'change_plan', 'backout_plan'];

const CUSTOM_PLANNING_FIELD = ({ id, name, placeholder, label, helptext, defaultField }, intl) => {
	return {
		id,
		custom: true, // fields via API
		defaultField,
		name,
		fieldName: name.replace('cf_', ''),
		title: label,
		emptyText: placeholder || intl.t('fs.changes.details.planning.custom_field_empty_text', { field: label }),
		successMsg: intl.t('fs.changes.details.planning.custom_field_save_success', { field: label }),
		deleteSuccessMsg: intl.t('fs.changes.details.planning.custom_field_delete_success', { field: label }),
		editText: intl.t('fs.changes.details.planning.custom_field_edit', { field: label }),
		addText: intl.t('fs.changes.details.planning.custom_field_new', { field: label }),
		helptext,
		stateType: 'change-planning-field',
		modelPropertyPath: defaultField ? name : name.replace('cf_', '')
	}
}

const CHANGE_STATUSES = {
	1: 'Open',
	2: 'Planning',
	3: 'Approval',
	4: 'Pending Release',
	5: 'Pending Review',
	6: 'Closed'
};

const CHANGE_STATUS_ID_BY_VALUE = Object.keys(CHANGE_STATUSES).reduce(
	(acc, id) => {
			acc[CHANGE_STATUSES[id].toUpperCase()] = +id;
			return acc;
	},
	{}
);

const ASSET_COLLISION_URL_CHANGE_DETAILS = `changes/detect-collision?planned_start_date={plannedStartDate}&planned_end_date={plannedEndDate}&change_id={changeId}`;
const ASSET_COLLISION_URL_NEW_CHANGE = `changes/detect-collision?planned_start_date={plannedStartDate}&planned_end_date={plannedEndDate}&item_ids={assetIds}`;
const D42_ASSET_COLLISION_NEW_URL = `changes/detect-collision?planned_start_date={plannedStartDate}&planned_end_date={plannedEndDate}`;

const SUMMARY_FIELDS = ['status', 'priority', 'agent', 'change_type', 'impact', 'risk', 'created_at'];

const SUMMARY_MODAL_CHANGE_CONFIG = {
	moduleName: 'change',
	detailsRoute: 'changes.show',
	summaryComponent: 'app-components/tcpr-common/summary-details/change',
	areFormFieldsRequired: true
};

export {
	DEFAULT_PLANNING_FIELDS,
	CUSTOM_PLANNING_FIELD,
	ASSET_COLLISION_URL_CHANGE_DETAILS,
	ASSET_COLLISION_URL_NEW_CHANGE,
	D42_ASSET_COLLISION_NEW_URL,
	CHANGE_STATUSES,
	CHANGE_STATUS_ID_BY_VALUE,
	SUMMARY_FIELDS,
	SUMMARY_MODAL_CHANGE_CONFIG
}
