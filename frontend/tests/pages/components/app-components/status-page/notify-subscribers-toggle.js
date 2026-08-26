import { isPresent, text, property, clickable } from 'ember-cli-page-object';

export default {
	scope: '[data-test-id="notify-subscribers-toggle"]',
	isPresent: isPresent(),

	checkbox: {
		scope: '.notify-subscribers-toggle-switch input[type="checkbox"]',
		isChecked: property('checked'),
	},

	clickCheckbox: clickable('.notify-subscribers-toggle-switch input[type="checkbox"]'),

	title: {
		scope: '.notify-subscribers-toggle-title',
		text: text(),
	},

	description: {
		scope: '.notify-subscribers-toggle-description',
		text: text(),
	},

	disabledOverlay: {
		scope: '[data-test-id="notify-subscribers-toggle-disabled-overlay"]',
		isPresent: isPresent(),
	},
};
