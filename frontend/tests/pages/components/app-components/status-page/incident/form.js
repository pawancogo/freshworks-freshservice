import { is } from 'ember-cli-page-object';
import serviceGroupList from 'freshservice/tests/pages/components/admin/status-page/service-group/list';
import NotifySubscribersToggle from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

export default {
	statusPageIncidentModal: {
		scope: '.status-page-publish-incident-modal',
		loader: {
			scope: '.template-selector-columns'
		},
		templatePicker:{
			scope: '#template-picker-panel[data-test-id="react-content-wrapper"]',
		},
		form: {
			scope: '[data-test-field-name="status-page-incident-form"]',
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
			startedOn: {
				scope: '[data-test-field-name="startedAt"]',
				error: {
					scope: '.form-field--errors',
				},
			},
			endedAt: {
				scope: '[data-test-field-name="endedAt"]',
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
		},
		impactedServices: {
			...serviceGroupList,
		},
		modalTitle: {
			scope: '.title',
		},
		bannerMessageState: {
			scope: '[data-test-id="fs-alert-id"] .content',
		},
		collapseExpandButton: {
			scope: '[data-test-id="collapse-expand-button"],[data-test-id="collapse-expand-btn-links"]',
		},
		updateAllStatusButton: {
			scope: '.ps-trigger-as-link',
		},
		submitButton: {
			scope: '[data-test-id="submit-btn"]',
			isDisabled: is(':disabled'),
		},
		cancelButton: {
			scope: '[data-test-id="cancel-btn"]',
		},
		closeModal: {
			scope: '[data-test-id="ember-modal-close"]',
		},
		notifySubscribersToggle: {...NotifySubscribersToggle},
	},
};
