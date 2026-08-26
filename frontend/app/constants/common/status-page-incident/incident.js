const STATUS_PAGE_INCIDENT_FORM_FIELDS = {
	name: 'status-page-incident-form',
	fields: [
		{
			inputType: 'text-field',
			name: 'title',
			label: 'fs.status_page.incident.form.title',
			autocomplete: 'off',
			editable: true,
			maxlength: 255,
			placeholder: 'fs.status_page.incident.form.enter_title',
			required: true,
			renderInPlace: true,
		},
		{
			inputType: 'textarea-field',
			name: 'description',
			label: 'fs.status_page.incident.form.description',
			placeholder:
				'fs.status_page.incident.form.enter_description',
			autocomplete: 'off',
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
			name: 'startedAt',
			editable: true,
			label: 'fs.status_page.incident.form.started_on',
			required: true,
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
		{
			inputType: 'date-time-split-field',
			name: 'endedAt',
			editable: false,
			hint: {
				asTooltip: true,
				helpText: 'fs.status_page.incident.form.resolved_on_hint',
				tooltipClasses: 'info-tooltip-container resolved-on-date-tooltip',
				tooltipPosition: 'bottom-start',
			},
			label: 'fs.status_page.incident.form.resolved_on',
			fieldOptions: {
				allowClear: true,
				triggerUpdate: true,
				firstOption: '00:00',
				lastOption: '00:00',
				step: '00:15',
				allowCreateOnBlur: true,
			},
			fieldClasses: 'incident-resolved-on-disabled'
		},
	],
};

const STATUS_INCIDENT_RESOLVE_FORM_FIELDS = {
	name: 'status-incident-resolve-form',
	fields: [
		{
			inputType: 'date-time-split-field',
			name: 'endedAt',
			editable: true,
			required: true,
			position: 1,
			label: 'fs.status_page.incident.form.resolved_on',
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
			label: 'fs.status_page.customization.custom_status.sortable_status_list.title_label',
			fieldClasses: 'update-status-dropdown',
			fieldOptions : { 
				componentPath : 'ui-components/form-fields/custom-option-select',
				customOptionComponent: 'ui-components/color-label'
			}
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
			fieldClasses: 'form-textarea-lg incident-resolve-message-field',
		},
	],
};

const RESOLVED_ON_VALIDATION_MESSAGE_KEYS = {
	EDIT_FORM: {
		onOrBefore: 'fs.status_page.tickets.widget.incident.validation.before_current_time',
		onOrAfter: 'fs.status_page.tickets.widget.incident.validation.after_started_at',
	},
	RESOLVED_ON_FORM: {
		onOrBefore: 'fs.status_page.tickets.widget.incident.validation.before_current_time',
		onOrAfter: 'fs.status_page.tickets.widget.incident.validation.after_started_at_with_date',
	},
}

export {
	STATUS_PAGE_INCIDENT_FORM_FIELDS,
	STATUS_INCIDENT_RESOLVE_FORM_FIELDS,
	RESOLVED_ON_VALIDATION_MESSAGE_KEYS
};
