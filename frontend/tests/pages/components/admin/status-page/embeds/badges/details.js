import { create } from 'ember-cli-page-object';
import { triggerEvent } from '@ember/test-helpers';
import inputField, {
	radioGroup,
	getColorInputFieldPageObject,
	toggleSwitchField,
	fileField,
} from 'freshservice/tests/pages/components/ui-components/form-field';
import { footer } from 'freshservice/tests/pages/components/admin/status-page/footer';
import preview from 'freshservice/tests/pages/components/admin/status-page/embeds/badges/preview';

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
		textColor: getColorInputFieldPageObject('settings.text_color'),
		statusLabel: {
			scope: '[data-test-field-name="settings.status_label"]',
			...inputField,
		},
		backgroundColor: getColorInputFieldPageObject('settings.text_bg_color'),
		roundedCorners: {
			scope: '[data-test-field-name="settings.rounded"]',
			...toggleSwitchField,
		},
		displayTimestamp: {
			scope: '[data-test-field-name="settings.display_timestamp"]',
			...toggleSwitchField,
		},
		timestampColor: getColorInputFieldPageObject('settings.timestamp_color'),
		tileFormat: {
			scope: '[data-test-field-name="settings.tile_format"]',
			...radioGroup,
		},
		displayText: {
			scope: '[data-test-field-name="settings.text"]',
			...inputField,
		},
		logo: {
			...fileField,
		},
		async addLogo(fileObject, attachment = 'logo') {
			await triggerEvent(
				`[data-test-field-name="${attachment}"] input.input-file-upload`,
				'change',
				{ files: [fileObject] }
			);
		},
	},
	preview: {
		scope: '.status-embed-preview-section',
		...preview
	},
	footer: {
		scope: '#status-embed-form-footer',
		...footer
	},
});
