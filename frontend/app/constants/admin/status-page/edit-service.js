const editServiceFormSchema = {
	name: 'status-page-edit-form',
	formOptions: { class: 'ember-form' },
	fields: [
		{
			name: 'name',
			label: 'fs.status_page.edit_service.status_page_display_name',
			inputType: 'text-field',
			editable: true,
			required: true,
			autocomplete: 'off',
		},
		{
			name: 'statusGroup',
			inputType: 'power-select-field',
			label: 'fs.status_page.edit_service.grouped_under',
			editable: true,
			optionLabelPath: 'name',
			allowNull: true,
			fieldOptions: {
				optionsComponent:
					'ui-components/dropdown/options-component/level-options',
				selectedItemComponent: 'ui-components/dropdown/select-option/with-parent-label',
				allowNull: true,
			},
			renderInPlace: true,
			fieldClasses: 'edit-service-components-dropdown'
		},
		{
			name: 'startDate',
			label: 'fs.status_page.edit_service.start_date',
			inputType: 'date-field',
			editable: true,
			disableCamelize: true,
			fieldOptions: {
				allowClear: false,
			},
		},
		{
			name: 'displayOptions',
			inputType: 'static-rich-text-field',
			visible: true,
			label: 'fs.status_page.edit_service_component.display_options',
			fieldClasses: 'mt24',
		},
		{
			name: 'uptimeHistory',
			inputType: 'render-component',
			label: 'fs.status_page.edit_service.uptime_history.title',
			fieldOptions: {
				componentPath: 'ui-components/switch-with-description',
				description: 'fs.status_page.edit_service.uptime_history.description',
				type: 'no-card'
			},
			fields: []
		},

	],
};

export { editServiceFormSchema };
