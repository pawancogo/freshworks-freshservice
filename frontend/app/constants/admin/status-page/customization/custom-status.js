const INCIDENTS = {
	name: 'incident_statuses_accordion',
	inputType: 'render-component',
	label: 'fs.status_page.customization.custom_status.incidents.title',
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle: 'fs.status_page.customization.custom_status.incidents.sub_title',
		expandOnInit: true,
		validationFields: [
			'incidentStatuses'
		]
	},
	fields: [
		{
			name: 'incidentStatuses',
			inputType: 'render-component',
			fieldOptions: {
				componentPath:
					'admin/status-page/customization/custom-status/sortable-status-list',
				disruptionType: 'Incident',
				limitProperty: 'incidentLimits'
			},
		},
	]
};

const MAINTENANCE = {
	name: 'maintenance_statuses_accordion',
	inputType: 'render-component',
	label: 'fs.status_page.customization.custom_status.maintenance.title',
	fieldOptions: {
		componentPath: 'ui-components/accordion-in-form',
		subTitle: 'fs.status_page.customization.custom_status.maintenance.sub_title',
		validationFields: [
			'maintenanceStatuses'
		]
	},
	fields: [
		{
			name: 'maintenanceStatuses',
			inputType: 'render-component',
			fieldOptions: {
				componentPath:
					'admin/status-page/customization/custom-status/sortable-status-list',
				disruptionType: 'Maintenance',
				limitProperty: 'maintenanceLimits'

			},
		},
	]
};

const CUSTOM_STATUS_FORM_SCHEMA = {
	name: 'status-page-custom-status-form',
	formOptions: { class: 'ember-form' },
	fields: [INCIDENTS, MAINTENANCE],
};

export { CUSTOM_STATUS_FORM_SCHEMA };
