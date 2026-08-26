import { text, attribute } from 'ember-cli-page-object';

export default {
	form: {
		scope: '[data-test-field-name="schedule-form"]',
		input: {
			scope: "[data-test-field-name='name'] input",
		},
		inputError: text("[data-test-field-name='name'] .form-field--errors"),
		agentGroup: {
			scope:
				'[data-test-field-name="agentGroupId"] .ember-power-select-trigger',
			disabled: attribute('aria-disabled'),
		},
		agentGroupValue: text('[data-test-field-name="agentGroupId"] .ember-power-select-selected-item'),
		agentGroupError: text(
			"[data-test-field-name='agentGroupId'] .form-field--errors"
		),
		description: {
			scope: '[data-test-field-name="description"] textarea',
		},
	},
	saveBtn: {
		scope: "[data-test-id='schedule-form-submit']",
	},
	cancelBtn: {
		scope: "[data-test-id='create-schedule-modal-cancel']",
	},
};
