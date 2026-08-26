const NEW_RELEASE_FIELDS_MAP = {
	default_workspace: 'power-select-field',
	default_status: 'power-select-field',
	default_impact: 'power-select-field',
	default_priority: 'power-select-field',
	default_group: 'power-select-field',
	default_agent: 'power-select-field',
	default_department: 'power-select-field',
	default_category: 'power-select-dependent-field',
	custom_dropdown: 'power-select-field',
	nested_field: 'power-select-dependent-field',
	default_planned_start_date: 'date-time-field',
	default_planned_end_date: 'date-time-field',
	default_planned_effort: 'text-field',
	default_description: 'textarea-field',
	default_subject: 'text-field',
	default_release_type: 'power-select-field',

	custom_text: 'text-field',
	custom_paragraph: 'textarea-field',
	custom_checkbox: 'checkbox-field',
	custom_date: 'date-time-field',
	custom_number: 'text-field',
	custom_decimal: 'text-field',
};

const RELEASE_DEFAULT_SELECTED_OPTIONS = {
	status: 1,
	impact: 1,
	priority: 1,
	releaseType: 1
};

const NO_CLEAR_OPTION_FIELDS = ['default_status', 'default_impact', 'default_priority'];

export { NEW_RELEASE_FIELDS_MAP, RELEASE_DEFAULT_SELECTED_OPTIONS, NO_CLEAR_OPTION_FIELDS }