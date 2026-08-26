import {
	text, property, collection, clickable, isVisible
} from 'ember-cli-page-object';

export default {
	scope: '[data-test-id="multi-select-with-tabs"]',
	placeholderValue: property('placeholder', '.ember-power-select-trigger-multiple-input'),
	dropdownOptionsShown: isVisible('.ember-power-select-options'),
	input: {
		scope: '.ember-power-select-trigger-multiple-input'
	},
	requestersTab: {
		scope: '[data-test-id="requesters-tab"]'
	},
	options: collection('.ember-power-select-options .ember-power-select-option:not(.ember-power-select-option--no-matches-message)', {
		typeLabel: text('.text-sec-small', { at: 0 }),
	}),
	selectedOptions: collection('.ember-power-select-trigger .ember-power-select-multiple-options .ember-power-select-multiple-option', {
		remove: clickable('.ember-power-select-multiple-remove-btn'),
	})
};
