import { processCustomFieldsValue } from 'freshservice/utils/common';

const NEW_CHANGE_FIELDS_MAP = {
	default_requester: 'auto-complete',
	default_workspace: 'power-select-field',
	default_status: 'power-select-field',
	default_impact: 'power-select-field',
	default_priority: 'power-select-field',
	default_group: 'power-select-field',
	default_agent: 'power-select-field',
	default_department: 'power-select-field',
	default_category: 'power-select-dependent-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',
	default_description: 'textarea-field',
	default_subject: 'text-field',
	default_change_window: 'power-select-field',
	default_change_type: 'power-select-field',
	default_risk: 'power-select-field',
	nested_field: 'power-select-dependent-field',

	custom_dropdown: 'power-select-field',
	custom_text: 'text-field',
	custom_paragraph: 'textarea-field',
	custom_checkbox: 'checkbox-field',
	custom_date: 'date-time-field',
	custom_number: 'text-field',
	custom_decimal: 'text-field',
	custom_lookup: 'auto-complete',
	custom_multi_lookup: 'auto-complete',
	custom_content: 'static-rich-text-field',
	custom_multi_select_dropdown: 'multi-select-dropdown-field',
};

const CHANGE_DEFAULT_SELECTED_OPTIONS = {
	changeType: 1,
	status: 1,
	impact: 1,
	risk: 1,
	priority: 1
};

const CHANGE_MATCHING_WINDOW_PAYLOAD = (model, accountId, associatedAssets = [], formFieldHash = {}, isD42Enabled = false) => {
	const payload = {
		subject: model.subject || '',
		change_body_attributes: {
			description_html: model.description?.toString()
		},
		change_type: model.changeType || '',
		// if department is search field, departmentId contain id, value hash
		department_id: model.departmentId?.id || model.departmentId || '',
		email: model.requesterId?.email || '',
		group_id: model.groupId || '',
		impact: model.impact || '',
		category: model.category || '',
		item_category: model.itemCategory || '',
		sub_category: model.subCategory || '',
		owner_id: model.responderId || '',
		planned_start_date: model.plannedStartDate || '',
		planned_end_date: model.plannedEndDate || '',
		priority: model.priority || '',
		requester_id: model.requesterId?.id || '',
		risk: model.risk || '',
		status: model.status || '',
		custom_field_attributes: processCustomFieldsValue(model, 'customFields', accountId, formFieldHash)
	};

	// Only add asset-related fields if D42 is disabled
	// The matching_windows API doesn't support D42 format or may not need assets at all
	if(!isD42Enabled) {
		payload['cmdb_requests_attributes'] = {
			item_ids: associatedAssets
		}
	}

	return payload;	
};

const CHANGE_SIDEBAR_TOP_SPACING = 16;

const NO_CLEAR_OPTION_FIELDS = ['default_status', 'default_impact', 'default_priority', 'default_change_type', 'default_risk'];

export { NEW_CHANGE_FIELDS_MAP, CHANGE_DEFAULT_SELECTED_OPTIONS, NO_CLEAR_OPTION_FIELDS, CHANGE_MATCHING_WINDOW_PAYLOAD, CHANGE_SIDEBAR_TOP_SPACING }
