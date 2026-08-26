import Component from '@glimmer/component';

export default class FormSectionComponent extends Component {
	/**
	 * Dynamic configuration for different field types
	 * This replaces the multiple if-else statements with a data-driven approach
	 */
	get fieldConfigs() {
		return {
			changePeriod: {
				titleKey: 'fs.status_page.schedule_maintenance.form.maintenance_duration',
				titleClass: '',
				hasAlert: true,
				alertId: 'mw-duration-alert',
				alertClass: 'mw-duration-alert',
				hasOption: false
			},
			autoCloseOnEndDateSettings: {
				titleKey: 'fs.status_page.schedule_maintenance.form.auto_close_on_end_date_settings.title',
				titleClass: '',
				hasAlert: false,
				hasOption: false
			},
			impactedServices: {
				titleKey: 'fs.status_page.schedule_maintenance.form.impacted_services',
				titleClass: '',
				hasAlert: false,
				hasOption: true,
				optionId: 'status-maintenance-field-option',
				optionClass: 'status-maintenance-field-option'
			},
			sendRemainders: {
				titleKey: 'fs.status_page.schedule_maintenance.form.send_reminders',
				titleClass: 'schedule-maintenance-remainders-title',
				hasAlert: false,
				hasOption: false
			}
		};
	}

	/**
	 * Returns the configuration for the current field based on schema fieldOptions.id
	 */
	get fieldConfig() {
		const fieldId = this.args.schema?.fieldOptions?.id;
		return fieldId ? this.fieldConfigs[fieldId] : null;
	}
}
