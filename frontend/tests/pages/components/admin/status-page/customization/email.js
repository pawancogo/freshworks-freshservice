
import { create, collection, attribute } from 'ember-cli-page-object';

import inputField from 'freshservice/tests/pages/components/ui-components/form-field';
import switchWithDescription from 'freshservice/tests/pages/components/ui-components/switch-with-description';

export default create({
	content: {
		scope: '.customization-email-section',
		title: {
			scope: '.title-section h2'
		},
		subTitle: {
			scope: '.title-section p'
		},
		form: {
			scope: 'form',
			sendFromEmail: {
				scope: '[data-test-field-name="emailConfigId"]',
				label: {
					scope: '.form-field--label'
				},
				dropdown: {
					scope: '.ember-basic-dropdown .ember-basic-dropdown-trigger',
					selectedItem: {
						scope: '.ember-power-select-selected-item'
					}
				},
				emailOptions: collection('.ember-basic-dropdown .ember-basic-dropdown-content .ember-power-select-option'),
				hint: {
					scope: '.form-hint-link',
					linkUrl: attribute('href'),
				}
			},
			replyToEmail: {
				scope: '.reply-to-email',
				draftInputField: {
					scope: '[data-test-field-name="settings.reply_email.draft_email"]',
					...inputField
				},
				sameAsSendFromEmailCheckbox: {
					scope: '.same-as-send-email-checkbox',
					input: {
						scope: '.ember-checkbox',
						checked: attribute('checked')
					},
					label: {
						scope: 'label'
					}
				},
				replyEmailStatus: {
					scope: '.reply-email-status',
				},
				verifyEmailBtn: {
					scope: '.verify-reply-email-btn',
					disabled: attribute('disabled')
				},
				replyEmailActions: {
					scope: '.reply-email-actions',
					refreshBtn: {
						scope: '[data-test-id="reply-email-refresh-btn"]'
					},
					deleteBtn: {
						scope: '[data-test-id="reply-email-delete-btn"]'
					}
				},
				verificationInfo: {
					scope: '.reply-email-verification-info',
					resendVerificationLink: {
						scope: '.resend-verification-reply-email-btn'
					},
				}
			},
			showUnsubscribeLink: {
				...switchWithDescription,
				scope: '[data-test-id="settings.show_email_unsubscribe"]'
			},
		}
	},
	footer: {
		scope: '#status-page-customization-footer',
		cancel: {
			scope: '.form-button--reset'
		},
		submit: {
			scope: '.form-button--submit'
		}
	},
	discardPopup: {
		scope: '.cancel-confirmation-modal',
		title: {
			scope: '.title'
		},
		footer: {
			scope: '.ember-modal-footer',
			submit: {
				scope: '[data-test-id="modal-submit"]'
			},
			cancel: {
				scope: '[data-test-id="modal-cancel"]'
			}
		}
	}
});
