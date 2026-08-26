import { property, clickable, collection, text } from 'ember-cli-page-object';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';

export default {
	scope: '[data-test-field-name="reminder_time_in_minutes"]',
	
	dropdown: {
		scope: '[data-test-field-name="reminder_time_in_minutes"] .ember-basic-dropdown .ember-power-select-trigger',
		isDisabled: property('aria-disabled'),
		click: clickable(),
		trigger: clickTrigger
	},
	
	options: {
		scope: '.ember-basic-dropdown-content',
		list: collection('.ember-power-select-options li', {
			text: text(),
			click: clickable()
		})
	},
	
	selectedValue: {
		scope: '.ember-power-select-selected-item',
		text: text()
	}
};
