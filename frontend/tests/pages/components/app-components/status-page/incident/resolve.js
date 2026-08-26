import {
	create,
	is,
	text,
	clickable,
	collection,
} from 'ember-cli-page-object';
import NotifySubscribersToggle from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

export default create({
	scope: '.status-incident-resolve-confirmation',

	notifySubscribersToggle: NotifySubscribersToggle,
	title: {
		scope: '.confirmation-side-modal-title',
	},
	modalHeadingClickAway: clickable('.confirmation-side-modal-title'),
	description: {
		scope: '.confirmation-side-modal-message',
	},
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
			clearDate: {
				scope: '.btn-no-bg',
			},
		},
		statusId: {
			scope: '[data-test-field-name="statusId"]',
			placeholder: text('.ember-power-select-placeholder'),
			openDropdown: clickable('.ember-power-select-trigger'),
			options: collection('.ember-power-select-option', {
				text: text(),
			}),
			selectedItem: text('.ember-power-select-selected-item'),
		},
		message: {
			scope: '[data-test-field-name="message"]',
			inputField: {
				scope: 'textarea',
			},
		},
		footer: {
			scope: '.cancel-confirmation-form-footer',
			cancelButton: {
				scope: '.form-button--reset',
			},
			resolveButton: {
				scope: '.form-button--submit',
			}
		}
	},
});
