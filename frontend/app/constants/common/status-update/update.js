const STATUS_UPDATE_FORM_FIELDS = {
	name: 'status-update-form',
	fields: [
		{
			name: 'statusId', 
			inputType: 'render-component',
			position: 1,
			optionValuePath: 'id',
			optionLabelPath: 'label',
			propertyName: 'statusId',
			placeholder: 'fs.status_page.tickets.widget.update.form.select_status',
			searchEnabled: false,
			disabled: false,
			label: 'fs.status_page.tickets.widget.update.form.select_status',
			fieldClasses: 'update-status-dropdown',
			fieldOptions : { 
				componentPath : 'ui-components/form-fields/custom-option-select',
				customOptionComponent: 'ui-components/color-label'
			}
		},
		{
			inputType: 'textarea-field',
			name: 'message',
			label: 'fs.status_page.tickets.widget.update.form.message',
			placeholder:
				'fs.status_page.tickets.widget.update.form.enter_message',
			autocomplete: 'off',
			position: 2,
			editable: true,
			required: true,
			renderInPlace: true,
			fieldOptions: {
				insertCannedResponse: true,
				canShowCannedResponseBackBtn: true,
				freddyCopilotOptions: ['writing-assistant']
			},
			fieldClasses: 'form-textarea-lg',
		},
		{
			inputType: 'date-time-split-field',
			name: 'postedOn',
			editable: true,
			position: 3,
			label: 'fs.status_page.tickets.widget.update.form.posted_on',
			required: false,
			fieldOptions: {
				allowClear: true,
				required: true,
				triggerUpdate: true,
				firstOption: '00:00',
				lastOption: '00:00',
				step: '00:15',
				allowCreateOnBlur: true,
			},
		},
	],
};

const STATUS_UPDATE_VISIBILITY = {
	PUBLIC: 1,
	PRIVATE: 2,
};


export { STATUS_UPDATE_FORM_FIELDS, STATUS_UPDATE_VISIBILITY };
