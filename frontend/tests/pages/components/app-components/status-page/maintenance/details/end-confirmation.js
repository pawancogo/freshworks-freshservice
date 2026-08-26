import { is, text, clickable, collection, isPresent } from 'ember-cli-page-object';

/** Shared with helpers that take a selector string (e.g. selectTime `confirmSelector`). */
export const confirmationSideModalTitleSelector =
	'[data-test-id="confirmation-side-modal-title"]';

/** Page object descriptor; pass to `create()` from ember-cli-page-object in the test module. */
const endConfirmationPageDefinition = {
	scope: '.status-maintenance-end-confirmation',
	isPresent: isPresent(),

	notifySubscribersToggleWithCustomClass: {
		scope: '.end-maintenance-notify-subscribers-toggle',
		isPresent: isPresent(),
	},

	modalTitleBlurArea: clickable(confirmationSideModalTitleSelector),

	form: {
		scope: '.ember-form',

		endedAt: {
			scope: '[data-test-field-name="endedAt"]',
			label: {
				scope: '.form-field--label',
			},
			error: {
				scope: '.form-field--errors',
			},
			inputField: {
				scope: '.date-text-field',
				isDisabled: is(':disabled'),
			},
			time: {
				scope: '.time-picker-wrapper .ember-basic-dropdown',
			},
			selectedTimeLabel: {
				scope: '.time-picker-wrapper .ember-power-select-selected-item',
			},
			timeSearchInput: {
				scope: '.time-picker-wrapper .ember-power-select-search-input',
			},
		},

		statusId: {
			scope: '[data-test-field-name="statusId"]',
			placeholder: text('.ember-power-select-placeholder'),
			openDropdown: clickable('.ember-power-select-trigger'),
			options: collection('.ember-power-select-option', {
				text: text(),
			}),
		},

		message: {
			scope: '[data-test-field-name="message"]',
			inputField: {
				scope: 'textarea',
			},
		},

		cancelButton: {
			scope: '.form-button--reset',
		},

		submitButton: {
			scope: '[data-test-id="status-maintenance-end-form-submit"]',
		},
	},
};

export default endConfirmationPageDefinition;
