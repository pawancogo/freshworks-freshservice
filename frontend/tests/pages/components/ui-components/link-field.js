import { collection } from 'ember-cli-page-object';
import formField from 'freshservice/tests/pages/components/ui-components/form-field';

export default {
	scope: '.link-field-container',
	labelField: {
		scope: '[data-test-field-name="label"]',
		trigger: {
			scope: '.ember-power-select-trigger',
		},
		selectedItem: {
			scope: '.ember-power-select-selected-item'
		},
		options: collection('.ember-power-select-option'),
		...formField
	},
	urlField: {
		scope: '[data-test-field-name="url"]',
		...formField
	}
};
