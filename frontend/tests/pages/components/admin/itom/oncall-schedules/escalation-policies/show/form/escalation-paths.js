import {
  collection
} from 'ember-cli-page-object';

const NOTIFY_DETAILS = {
	notifiersField: {
		dropdownTrigger: '[data-test-field-name="notifiers"] .ember-basic-dropdown',
		value: collection('[data-test-field-name="notifiers"] .ember-power-select-multiple-options li'),
		tabList: collection('[data-test-field-name="notifiers"] .ember-power-select-dropdown .ember-power-select-multiple-list .ember-power-select-group', {
			agentValue: collection('.ember-power-select-single-list .ember-power-select-option')
		}),
		agentTab: {
			scope: '[data-test-id="1-tab"]'
		}
	},
	channelsField: {
		dropdownTrigger: '[data-test-field-name="channels"] .ember-basic-dropdown',
		value: collection('[data-test-field-name="channels"] .ember-power-select-multiple-options li', {
			removeBtn: {
				scope: '.ember-power-select-multiple-remove-btn'
			}
		})
	},
	notifyInterval: {
		scope: '[data-test-field-name="notify_interval"]',
		input: {
			scope: 'input',
		},
	},
	timeUnit: {
		dropdownTrigger: '[data-test-field-name="unit"] .ember-basic-dropdown'
	}
}

export default {
	deleteEpLvlBtn: {
		scope: '[data-test-id="remove-level"]'
	},
  epPathDefaultContainer: {
		scope: '.ep-path-default-container',
		...NOTIFY_DETAILS,
		error: collection('.form-field--errors'),
	},
	epRuleContainer: {
		scope: '.rule-container-ep',
		ruleRows: {
			scope: '.rule-rows',
			ruleRow: collection('.rule-row', {
				deleteBtn: {
					scope: '[data-test-id="remove-condition"]'
				},
				...NOTIFY_DETAILS
			}),
		},
		addBtn: {
			scope: '[data-test-id="add-condition"]'
		},
	}
};
