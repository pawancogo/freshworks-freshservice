import { collection } from 'ember-cli-page-object';
export default {
	modal: {
		scope: '.feedback-modal',
		banner: {
			scope: '.feedback-banner',
		},
		title: {
			scope: '.title',
		},
		form: {
			scope: '[data-test-field-name="feedback-modal-form"]',
			properties: {
				options: {
					scope: '.feedback-checkbox-group',
					list: collection('.checkbox-field', {
						checkbox: {
							scope: 'input[type="checkbox"]',
						},
					}),
				},
			},
			comments: {
				scope: '[data-test-field-name="feedbackComments"]',
				inputField: {
					scope: 'textarea',
				},
			},
		},
		footer: {
			scope: '.feedback-form-footer',
			submitBtn: {
				scope: '[data-test-id="submit-btn"]',
			},
			cancelBtn: {
				scope: '[data-test-id="cancel-btn"]',
			},
		},
	},
};
