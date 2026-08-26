import { create, clickable, text } from 'ember-cli-page-object';

export default create({
    pirDetailsContainer: {
        scope: '[data-test-id="pir-details-sections"]',
				headerContainer: {
					scope: '.header-container',
					leftSection: {
						scope: '.left-section',
						subject: {
							scope: '[data-test-id="pir-report-subject"]',
							editBtn: {
								scope: '.edit-btn'
							},
							pirApprovalStatus: {
								scope: '[data-test-id="pir-approval-status"]'
							}
						}
					},
					rightSection: {
						scope: '.right-section',
						approvalHistoryBtn: {
							scope: '[data-test-id="approval-history-btn"]'
						},
						moreButtonContainer: {
							moreButtonClick: clickable('[data-test-id="more-options"]'),
							editButtonClick: clickable('[data-test-id="edit-btn"]'),
							deleteButtonClick: clickable('[data-test-id="delete-btn"]'),
						},
						shareButtonClick: clickable('[data-test-id="share-btn"]'),
					}
				},
    },
	footerContainer: {
		scope: '[data-test-id="post-incident-report-footer"]',
		closeBtn: {
			scope: '[data-test-id="close-btn"]'
		},
		sendForApprovalBtn: {
			scope: '[data-test-id="send-for-approval-btn"]'
		},
		publishBtn: {
			scope: '[data-test-id="publish-btn"]'
		},
		closeBtnClick: clickable('[data-test-id="close-btn"]'),
		withdrawRequestBtn:{
			scope: '[data-test-id="withdraw-request-btn"]',
		}
	},

    pirDisplayId: {
        scope: '[data-test-id="pir-display-id"]'
    },

    pirUpdatedAt: {
        scope: '[data-test-id="pir-report-updated-at"]'
    },

    pirReportSubject: {
        scope: '[data-test-id="pir-report-subject"]'
    },

    reportTable: {
        scope: '[data-test-table="post-incident-report-table"]'
    },

    exportDdButton: {
        scope: '[data-test-button="export-pir-button"]'
    },

    exportDdPdfOption: {
        scope: '[data-test-dd-option="pdf"]'
    },

    exportDdDocxOption: {
        scope: '[data-test-dd-option="docx"]'
    },

	pirApprovalHistoryModal: {
		scope: '.pir-approval-history-modal',
		emptyApprovalSection: {
			scope: '[data-test-id="empty-approval-section"]',
		},
		header: {
			scope: '.ember-modal-header',
			closeBtn: {
				scope: '[data-test-id="ember-modal-close"]',
			},
			title: {
				scope: '.title',
			},
		},
		requestApprovalGroupBtn: {
			scope: '[data-test-id="request-approval-group"]',
		},
		updateRequestBtnClick: clickable('[data-test-id="update-request-link"]'),
	},

	createApprovalGroupModal: {
		scope: '.approval-modal',
		header: {
			scope: '.ember-modal-header',
			closeBtn: {
				scope: '[data-test-id="ember-modal-close"]',
			},
		},
	},
	actionConfirmationModal: {
		scope: '.pir-action-confirmation-modal',
		header: {
			scope: '.ember-modal-header .title',
		},
		body: {
			scope: '[data-test-id="ui-modal-body"]',
		},
		footer: {
			scope: '.ember-modal-footer',
			cancelBtn: {
				scope: '[data-test-id="modal-cancel"]',
			},
			continueBtn: {
				scope: '[data-test-id="modal-submit"]',
			},
		},
	},

	deleteConfirmationModal: {
		scope: '.pir-delete-confirmation-modal',
		header: {
			scope: '.ember-modal-header .title',
		},
		body: {
			scope: '[data-test-id="ui-modal-body"]',
		},
		footer: {
			scope: '.ember-modal-footer',
			cancelBtn: {
				scope: '[data-test-id="modal-cancel"]',
			},
			deleteBtn: {
				scope: '[data-test-id="modal-submit"]',
			},
		},
	},

		editSubjectModal: {
			scope: '.edit-subject-modal',
			title: {
				scope: '.title',
			},
			form: {
				scope: '.edit-subject-modal-form',
				editField: {
					scope: '.text-field',
					input: {
						scope: 'input',
					},
				},
			},
			footer: {
				scope: '.edit-subject-modal-form-footer',
				cancelBtn: {
					scope: '[data-test-id="cancel-btn"]',
				},
				saveBtn: {
					scope: '[data-test-id="save-btn"]',
				},
			}
		},
	notification: {
		refreshButton: {
			scope: '[data-test-id="refresh-notification"]',
		},
		refreshButtonLabel: text(
			'.notification-with-close-wrapper .notification-label'
		),
		closeButton: {
			scope: '.notification-with-close-wrapper .refresh-notification-close',
		},
	},
});