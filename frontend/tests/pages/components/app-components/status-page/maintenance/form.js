import { create, is, collection, clickable, text } from 'ember-cli-page-object';
import serviceGroupList from 'freshservice/tests/pages/components/admin/status-page/service-group/list';
import NotifySubscribersToggle from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

export default create({
	statusPageMaintenanceModal: {
		scope: '.schedule-maintenance-form',
		/**
		 * Option nodes while a time-picker dropdown is open (rendered in EPS wormhole).
		 * Use when at most one time picker is expanded.
		 */
		openTimePickerDropdownOptions: collection(
			'.ember-basic-dropdown-content .ember-power-select-option',
			{
				optionText: text(),
			},
			{ resetScope: true }
		),
		loader: {
			scope: '.template-selector-columns'
		},
		templatePicker:{
			scope: '#template-picker-panel[data-test-id="react-content-wrapper"]',
		},
		form: {
			scope: '[data-test-field-name="status-maintenance-form"]',
			title: {
				scope: '[data-test-field-name="title"]',
				inputField: {
					scope: 'input',
				},
				error: {
					scope: '.form-field--errors',
				},
			},
			description: {
				scope: '[data-test-field-name="description"]',
				textareaField: {
					scope: 'textarea',
				},
				error: {
					scope: '.form-field--errors',
				},
			},
			cannedResponseButton: {
				scope: '.insert-canned-response',
			},
			startedAt: {
				scope: '[data-test-field-name="startedAt"]',
				inputField: {
					scope: 'input',
				},
				label: {
					scope: '.form-field--label'
				},
				error: {
					scope: '.form-field--errors',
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
			endedAt: {
				scope: '[data-test-field-name="endedAt"]',
				inputField: {
					scope: 'input',
				},
				label: {
					scope: '.form-field--label'
				},
				error: {
					scope: '.form-field--errors',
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
			automationSettings: {
				scope: '.auto-close-on-end-date-container',
				toggle: {
					scope: '[data-test-field-name="isAutoEndEnabled"] .toggle-switch-fieldset .toggle-switch input'
				}
			},
			notifyOptionsList: collection('.checkbox-field', {
				clickCheckbox: clickable('input[type="checkbox"]')
			}),
		},
		
		submitButton: {
			scope: '[data-test-id="sm-form-submit"]',
			isDisabled: is(':disabled'),
		},
		cancelButton: {
			scope: '[data-test-id="sm-form-cancel"]',
		},
		closeModal: {
			scope: '[data-test-id="ember-modal-close"]',
		},
		modalTitle: {
			scope: '.title',
		},
		bannerMessageState: {
			scope: '[data-test-id="fs-alert-id"] .content',
		},
		impactedServices: {
			...serviceGroupList,
		},
		mwAlertMessage: {
			scope: '.mw-alert .mw-alert-message'
		},
		notifySubscribersToggle: {...NotifySubscribersToggle},
	},
});
