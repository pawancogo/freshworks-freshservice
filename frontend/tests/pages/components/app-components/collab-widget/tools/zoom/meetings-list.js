import { create, text, collection } from 'ember-cli-page-object';

const meetingsListWidget = create({
	scope: '[data-test-id="zoom-meetings-list-container"]',
	createMeetingButton: {
		scope: '[data-test-id="create-meeting-btn"]',
	},
	moreMeetingsButton: {
		scope: '[data-test-id="more-meetings-btn"]',
	},
	newMeetingButton: {
		scope: '[data-test-id="view-all-new-meeting-btn"]',
	},
	meetingsList: collection(
		'[data-test-id="zoom-communication-widget-list-item"]',
		{
			meetingUrl: text('[data-test-id="meeting-url"]'),
			meetingId: text('[data-test-id="meeting-id"]'),
			meetingPassword: text('[data-test-id="meeting-password"]'),
			moreActionsButton: {
				scope: '[data-test-id="more-action-btn"]',
			},
			meetingActionsDropdown: {
				scope: '[data-test-id="list-actions"]',
				deleteButton: {
					scope: '[data-test-id="delete-btn"]',
				},
				copyButton: '[data-test-id="copy-btn"]',
			},
			meetingEndedMessage: text('[data-test-id="meeting-ended-message"]'),
			meetingEndedTime: text('[data-test-id="meeting-started-time"]'),
			viewTranscript: {
				scope: '[data-test-id="view-transcript"]',
			},
			transcriptIcon: {
				scope: '[data-test-id="view-transcript"]',
			},
		}
	),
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

const allMeetingsModal = create({
	scope: '.zoom-meetings-list-container.ember-modal-side',
	modalTitle: text('#modal-title'),
	meetingsList: collection(
		'[data-test-id="zoom-communication-widget-list-item"]',
		{
			moreActionsButton: {
				scope: '[data-test-id="more-action-btn"]',
			},
			meetingActionsDropdown: {
				scope: '[data-test-id="list-actions"]',
				deleteButton: {
					scope: '[data-test-id="delete-btn"]',
				},
			},
		}
	),
	newMeetingButton: {
		scope: '[data-test-id="view-all-new-meeting-btn"]',
	},
});

export { meetingsListWidget, allMeetingsModal };
