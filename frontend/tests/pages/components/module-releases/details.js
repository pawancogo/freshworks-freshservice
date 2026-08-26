import { clickable, create, fillable, text, value } from 'ember-cli-page-object';

export default create({
	subject: text('[data-test-id="subject-text"]'),
	description: text('[data-test-id="release-details-description-wrapper"] .freddy-translate-content-container'),
	clickEditButton: clickable('#edit-releases-btn'),

	EditFormModal: {
		scope: '.releases-edit-form-container',
		fields: {
			subject: {
				scope: '[data-test-field-name="subject"]',
				content: value('[name="release[subject]"]'),
				fillValue: fillable('[name="release[subject]"]')
			},
			description: {
				scope: '[data-test-field-name="description"]',
				content: text('.froala-editor-container .fr-element'),
				fillValue: fillable('.froala-editor-container .fr-element')
			},
			attachment: {
				scope: 'input[type=file]#attach_file',
			},
			requester: {
				scope: '[data-test-field-name="requesterId"]',
			},
		},
		buttons: {
			submit: {
				scope: '[data-test-id="releases-edit-form-submit"]',
			},
			cancel: {
				scope: '[data-test-id="modal-cancel"]',
			}
		}
	},
	SummaryCard: {
		scope: '#release-summary-widget',
		fields: {
			status: text('[data-test-id="status-field"]'),
			priority: text('[data-test-id="summary-priority-value"]'),
			releaseType: text('[data-test-id="summary-release-type-value"]'),
			workDates: {
				scope: '.summary-plan-dates',
				startDate: text('[data-test-id="summary-start-date-value"]'),
				endDate: text('[data-test-id="summary-end-date-value"]')
			}
		}
	},

	QuickActions: {
		scope: '.quick-actions-bar .release-quick-action',
		moreBtn: {
			click: clickable('[data-test-id="release-quick-action-more-trigger"]'),
			markAsCompleted: {
				scope: '[data-test-id="release-quick-action-close-btn"]'
			}
		}
	},

	PropertyForm: {
		fields: {
			scope: '[data-test-id="release-property-form"]'
		},
		updateBtn: { // during sticky, will not be under the form scope
			scope: '[data-test-id="release-property-form-submit"]'
		}
	},

	ConfirmationModal: {
		scope: '.completed-confirmation-modal ',
		workStartDate: {
			scope: '[data-test-field-name="workStartDate"]',
			errorMsg: { scope: '.form-field--errors' }
		},
		workEndDate: {
			scope: '[data-test-field-name="workEndDate"]',
			errorMsg: { scope: '.form-field--errors' }
		},
		cancelBtn: { scope: '[data-test-id="modal-cancel"]' },
		confirmBtn: { scope: '[data-test-id="modal-confirm-button"]' }
	},
});
