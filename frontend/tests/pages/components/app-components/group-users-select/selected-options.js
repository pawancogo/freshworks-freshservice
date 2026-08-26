import {
	create, text, hasClass
} from 'ember-cli-page-object';

export default create({
	scope: '[data-test-id="selected-option"]',
	primaryLabel: text('[data-test-id="option-primary-data"]'),
	secondaryLabel: {
		scope: '[data-test-id="option-sec-data"]'
	},
	hasErrorClass: hasClass('ember-power-select-multiple-option-error', '.ember-power-select-multiple-option', {
		resetScope: true
	})
});
