import { text, collection } from 'ember-cli-page-object';

const NOTIFY_DETAILS = {
	notifiersField: {
		dropdownTrigger: '.oncall-ep-show-sh-section [data-test-field-name="notifiers"] .ember-basic-dropdown',
		value: collection('[data-test-field-name="notifiers"] .ember-power-select-options li'),
		input: {
			scope: '[data-test-field-name="notifiers"] .ember-power-select-trigger-multiple-input'
		}
	},
	channelsField: {
		dropdownTrigger: '.oncall-ep-show-sh-section [data-test-field-name="channels"] .ember-basic-dropdown',
		value: collection('[data-test-field-name="channels"] .ember-power-select-multiple-options li')
	},
	notifyInterval: {
		scope: '[data-test-field-name="notify_interval"]',
		input: {
			scope: 'input',
		},
	},
}

export default {
	stakeholderSection: {
		scope: '.oncall-ep-show-sh-section',
		...NOTIFY_DETAILS,
		requesterTab: {
			scope: '[data-test-id="requesters-tab"]',
		},
		channelError: text('.sh-channels .form-field--errors'),
	},
};
