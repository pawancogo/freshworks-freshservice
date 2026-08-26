import {
	text, property, collection, clickable, create, isVisible
} from 'ember-cli-page-object';

export default create({
	scope: '[data-test-field-name="notify"]',
	label: {
		scope: '.form-field--label'
	},
	placeholderValue: property('placeholder', '.ember-power-select-trigger-multiple-input'),

	groupsTab: {
		scope: '[data-test-id="groups-tab"]',
		isSelected: property('aria-selected', '[data-test-id="groups-tab"]', {}, {
			resetScope: true
		}),
	},
	usersTab: {
		scope: '[data-test-id="users-tab"]'
	},

	groups: collection('.ember-power-select-options .ember-power-select-option:not(.ember-power-select-option--no-matches-message)', {
		typeLabel: text('.text-sec-small'),
	}),

	users: collection('.ember-power-select-options .ember-power-select-option:not(.ember-power-select-option--no-matches-message)', {
		typeLabel: text('.text-sec-small', { at: 0 }),
	}),

	noOptionsMessageShown: isVisible('.ember-power-select-options .ember-power-select-option--no-matches-message'),

	selectedOptions: collection('.ember-power-select-trigger .ember-power-select-multiple-options .ember-power-select-multiple-option', {
		remove: clickable('.ember-power-select-multiple-remove-btn'),
	})
});
