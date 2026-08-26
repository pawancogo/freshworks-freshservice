import { DATE_CHOICES, CLIENT_STATE_CHOICES } from '../module-view';

const CLIENT_FILTER_FORM = {
	name: 'client-filter-form',
	formOptions: { class: 'ember-form', reApplyValidations: true },
	fields: [
		{
			position: 1,
			name: 'state',
			fieldName: 'state',
			label: 'fs.common.status',
			dom_type: 'multi-select-dropdown-field',
			defaultField: true,
			choices: CLIENT_STATE_CHOICES
		},
		{
			position: 2,
			name: 'created_at',
			fieldName: 'created_at',
			label: 'fs.common.created',
			dom_type: 'dependent-date-range-field',
			defaultField: true,
			fieldOptions: {
				allowClear: true,
			},
			choices: DATE_CHOICES,
		}
	],
};

export { CLIENT_FILTER_FORM, CLIENT_STATE_CHOICES };
