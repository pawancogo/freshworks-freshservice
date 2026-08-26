import { create } from 'ember-cli-page-object';
import inputField, {
	radioGroup,
	getColorInputFieldPageObject
} from 'freshservice/tests/pages/components/ui-components/form-field';
import { footer } from 'freshservice/tests/pages/components/admin/status-page/footer';

export default create({
	scope: '.status-embed-details-layout',
	form: {
		scope: '.status-embed-form-section',
		header: {
			scope: '.status-embed-form-header',
		},
		name: {
			scope: '[data-test-field-name="name"]',
			...inputField,
		},
		style: {
			scope: '[data-test-field-name="style"].radio-group',
			...radioGroup,
		},
		position: {
			scope: '[data-test-field-name="settings.position"].radio-group',
			...radioGroup,
		},
		incidentTextColor: getColorInputFieldPageObject('settings.incident_text_color'),
		incidentBgColor: getColorInputFieldPageObject('settings.incident_bg_color'),
		maintenanceTextColor: getColorInputFieldPageObject('settings.maintenance_text_color'),
		maintenanceBgColor: getColorInputFieldPageObject('settings.maintenance_bg_color'),
	},
	footer: {
		scope: '#status-embed-form-footer',
		...footer
	},
});
