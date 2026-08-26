const TIME_ENTRY_FIELD_CONFIG_BY_NAME = {
	'time_spent': {
		fieldClasses: 'inline-elem',
		hint: true
	},
	'billable': {
		fieldClasses: 'billable'
	},
	'task_id': {
		name: 'task',
		allowNull: true,
		optionTargetPath: 'tasks',
		optionLabelPath: 'title',
		optionValuePath: '',
		fieldOptions: {
			hasDefaultChoices: true,
			multiple: false,
			creatable: false,
			optionsComponent: 'form-fields/task-search-field/select-option',
			selectedItemComponent: 'form-fields/task-search-field/selected-option',
			searchEnabled: true
		},
		fieldClasses: 'task-search-field'
	},
	'user_id': {
		name: 'agent_id',
		allowNull: false,
		getChoices: [],
		fieldOptions: {
			allowClear: false
		}
	}
}

export default TIME_ENTRY_FIELD_CONFIG_BY_NAME;
