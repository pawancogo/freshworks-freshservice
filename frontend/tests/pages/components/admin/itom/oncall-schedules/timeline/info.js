import { text, attribute, hasClass, isVisible, clickable } from 'ember-cli-page-object';

export default {
	scope: '.event-profile',
	agentClass: attribute('class'),
	
	// Display mode selectors
	avatar: {
		scope: '.profile-img',
	},
	profileInfo: {
		scope: '.profile-info',
		name: text('.profile-name'),
		email: text('.profile-email'),
		phone: text('.profile-phone'),
		startDate: {
			scope: '.profile-start-date',
			label: text('label'),
			value: text('span'),
		},
		endDate: {
			scope: '.profile-end-date',
			label: text('label'),
			value: text('span'),
		},
	},
	provideCoverageBtn: {
		scope: '.provide-coverage',
		click: clickable(),
	},
	overrideActions: {
		scope: '.override-action',
		editBtn: {
			scope: '[data-test-id="override-edit-btn"]',
			click: clickable(),
		},
		deleteBtn: {
			scope: '[data-test-id="override-delete-btn"]',
			click: clickable(),
		},
	},
	
	// Edit mode selectors
	editForm: {
		scope: '[data-test-id="shift-override-form"]',
		isVisible: isVisible(),
		title: text('.title'),
		agentSelect: {
			scope: '.override-agent-select',
			label: text('label'),
			dropdown: {
				scope: '.ember-power-select-trigger',
			},
		},
		fromField: {
			scope: '.event-date-field:nth-child(3)',
			hasError: hasClass('shiftoverride-coverage-error'),
		},
		toField: {
			scope: '.event-date-field:nth-child(4)',
			hasError: hasClass('shiftoverride-coverage-error'),
		},
		errorMessage: text('.form-field--errors'),
		cancelBtn: {
			scope: '.event-coverage-buttons .btn:not(.btn-primary)',
			click: clickable(),
		},
		saveBtn: {
			scope: '[data-test-id="override-save-btn"]',
			disabled: attribute('disabled'),
		},
	},
};
