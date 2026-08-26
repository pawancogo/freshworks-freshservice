import { attribute } from 'ember-cli-page-object';
import { collection } from 'ember-cli-page-object';

export default {
	writingAssistantContainer: {
		scope: '.writing-assistant-container',
		writingAssistantTrigger: {
			scope: '.ember-power-select-trigger',
			disabled: attribute('aria-disabled'),
		},
		writingAssistantDropdownOptions: collection(
			'.ember-power-select-dropdown .ember-power-select-option'
		),
	},
	tooltip: {
		scope: '.writing-assistant-tooltip',
	},
	writingAssistantInFroala: {
		scope: '.writing-assistant-in-froala-editor'
	}
};
