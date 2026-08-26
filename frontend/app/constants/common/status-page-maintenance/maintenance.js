const STATUS_MAINTENANCE_END_FORM_FIELDS = {
	name: 'status-maintenance-end-form',
	fields: [
		{
			inputType: 'date-time-split-field',
			name: 'endedAt',
			editable: true,
			required: true,
			position: 1,
			label: 'fs.status_page.schedule_maintenance.form.completed_on',
			fieldOptions: {
				allowClear: true,
				triggerUpdate: true,
				firstOption: '00:00',
				lastOption: '00:00',
				step: '00:15',
				allowCreateOnBlur: true,
			},
		},
		{
			name: 'statusId',
			inputType: 'render-component',
			position: 2,
			optionValuePath: 'id',
			optionLabelPath: 'label',
			propertyName: 'statusId',
			placeholder: 'fs.status_page.tickets.widget.update.form.select_status',
			searchEnabled: false,
			disabled: false,
			label:
				'fs.status_page.customization.custom_status.sortable_status_list.title_label',
			fieldClasses: 'update-status-dropdown',
			fieldOptions: {
				componentPath: 'ui-components/form-fields/custom-option-select',
				customOptionComponent: 'ui-components/color-label',
			},
		},
		{
			inputType: 'textarea-field',
			name: 'message',
			label: 'fs.common.message',
			autocomplete: 'off',
			editable: true,
			maxlength: 1024,
			position: 3,
			renderInPlace: true,
			fieldClasses: 'form-textarea-lg maintenance-end-message-field',
		},
	],
};

const END_VALIDATION_MESSAGE_KEYS = {
  onOrBefore: 'fs.status_page.schedule_maintenance.end.validation.before_current_time',
	onOrAfter: 'fs.status_page.schedule_maintenance.end.validation.after_started_at_with_date',
};

export {
  STATUS_MAINTENANCE_END_FORM_FIELDS,
  END_VALIDATION_MESSAGE_KEYS
}