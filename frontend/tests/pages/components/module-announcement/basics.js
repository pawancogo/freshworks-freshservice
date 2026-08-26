import { create, fillable, clickable } from 'ember-cli-page-object';

export default create({
	title: fillable('[data-test-field-name="title"] input'),
	description: fillable('[data-test-field-name="bodyHtml"] .fr-element'),
	manageBy: {
		scope: '[data-test-field-name="workspaceId"]'
	},
	titleFieldValidationError: {
		scope: '[data-test-field-name="title"] .form-field--errors'
	},
	proceedToScheduleTab: clickable('[data-test-id="proceed-basics-tab-button"]')
});
