import { clickable, create, collection, isVisible, attribute, triggerable, property, text } from 'ember-cli-page-object';

export default create({
	viewStatus: clickable('[data-test-id="signature-status-modal-trigger"]'),
	signatureActivityModal: isVisible('.signature-status-modal'),
	signRejectedBannerShown: isVisible('.sign-rejected-info'),
	signExpiredBannerShown: isVisible('.sign-expired-info'),
	signCancelledBannerShown: isVisible('.sign-cancelled-info'),
	refreshSignStatus: clickable('[data-test-id="refresh-sign-status"]'),
	rows: collection('[data-test-id="card-table-body"] [data-test-id="card-table-row"]', {
		cells: collection('[data-test-id="card-table-cell"]', {
			style: attribute('style')
		}),
		statusCell: {
			scope: '[data-test-id="sign-status-banner"]',
			text: text()
		},
		activityCell: {
			scope: '[data-test-id="activity-cell"]',
			state: attribute('data-test-id'),
			sendReminderBtn: {
				scope: '[data-test-id="send-sign-remainder-btn"]',
				click: clickable(),
				isDisabled: property('disabled')
			},
			reminderBtnContainer: {
				scope: '[data-test-id="ac-action-container"]',
				isVisible: isVisible(),
				hover: triggerable('mouseenter')
			},
			signeeCompletedData: {
				scope: '[data-test-id="sign-completed"]',
				isVisible: isVisible()
			},
			signeeRejectedData: {
				scope: '[data-test-id="sign-rejected"]',
				isVisible: isVisible()
			},
			signeeOtherStates: {
				scope: '[data-test-id="sign-other-states"]',
				isVisible: isVisible()
			},
			rejectedReasion: {
				scope: '[data-test-id="rejected-reason"]',
				isVisible: isVisible()
			}
		}
	}),
	cancelSignaturesBtn: {
		scope: '.cancel-signatures-btn',
		click: clickable(),
		isVisible: isVisible()
	}
});
