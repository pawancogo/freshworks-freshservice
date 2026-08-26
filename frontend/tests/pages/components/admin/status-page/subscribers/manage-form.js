import {
	clickable,
	create,
	collection,
	text,
	attribute,
	isPresent,
} from 'ember-cli-page-object';

const SELECTORS = {
	TITLE: '[data-test-id="status-new-title"]',
	SAVE_BUTTON: '[data-test-id="manage-subscribers-save-button"]',
	CANCEL_BUTTON: '.btn.btn-secondary',
	SERVICE_GROUP: '.status-pg-service-group',
	SERVICE_SELECT_ALL: '#services-select-all-checkbox',
	SERVICE_CHECKBOX: '[data-test-id="input-checkbox"]',
	ERROR_TEXT: '.form-field--errors',
};

export default create({
	title: text(SELECTORS.TITLE),
	saveButton: clickable(SELECTORS.SAVE_BUTTON),
	cancelButton: clickable(SELECTORS.CANCEL_BUTTON),
	isServiceGroupVisible: isPresent(SELECTORS.SERVICE_GROUP),
	serviceGroup: {
		scope: SELECTORS.SERVICE_GROUP,
		selectAllCheckbox: {
			scope: SELECTORS.SERVICE_SELECT_ALL,
			checked: attribute('checked'),
			click: clickable('input'),
		},
		serviceCheckboxes: collection(SELECTORS.SERVICE_CHECKBOX, {
			checked: attribute('checked'),
			click: clickable(),
			label: text('label'),
		}),
	},
	errorText: text(SELECTORS.ERROR_TEXT),
});
