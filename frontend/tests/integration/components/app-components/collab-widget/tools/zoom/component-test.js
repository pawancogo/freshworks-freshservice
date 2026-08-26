import sinon from 'sinon';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setProperties } from '@ember/object';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { selectChoose } from 'ember-power-select/test-support';
import {
	meetingsListWidget,
	allMeetingsModal,
} from 'freshservice/tests/pages/components/app-components/collab-widget/tools/zoom/meetings-list';
import { communicationImportModal } from 'freshservice/tests/pages/components/app-components/collab-widget/communication-import';
import { communicationPreviewModal } from 'freshservice/tests/pages/components/app-components/collab-widget/tools/zoom/communication-preview';
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { MEETINGS_LIMIT } from 'freshservice/constants/app-components/collab-widget/zoom';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import NOTIFICATIONS from 'freshservice/tests/data/mock-rts-notifications-for-entity-details';
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import TimeUtil from 'freshservice/utils/time-util';
import {
	MOCK_ZOOM_COMMUNICATION_DETAILS,
	MOCK_ZOOM_PREVIEW_DATA,
} from 'freshservice/mirage/constants/communication-import';

const USER_PRIVILEGES = ['delete_meeting'];
const TEST_USER_WITH_ACCESS = {
	scoped_privileges: { 0: USER_PRIVILEGES, 1: [], 2: [], 3: [] },
};
const TEST_USER_WITHOUT_ACCESS = {
	scoped_privileges: { 0: [], 1: [], 2: [], 3: [] },
};

const MOCK_USER_DETAILS = [
	{
		id: 101,
		details: 'Test user <sample@freshservice.com>',
		value: 'Support Test',
	},
	{
		id: 102,
		details:
			'Christopher Nolan Team dancing <christopher.nolan@freshservice.com>',
		value: 'Christopher Nolan team',
	},
];

const agentSearchStub = (context) => {
	let requestHandlerStub = sinon.stub().returns({ results: MOCK_USER_DETAILS });
	context.server.get('api/_/search/autocomplete/agents', requestHandlerStub);
};

const communicationPreviewStub = (context) => {
	context.server.get(
		MOCK_ZOOM_COMMUNICATION_DETAILS.attachments[0].attachment_url,
		() => {
			return MOCK_ZOOM_PREVIEW_DATA.previewContent;
		}
	);
};

module(
	'Integration | Component | AppComponents | CollabWidget | Tools | Zoom',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.intl = this.owner.lookup('service:intl');
			const ticket = this.store.createRecord('ticket', {
				id: 1,
				workspaceId: workspaceData[0].workspace.id,
			});
			setProperties(this, {
				source: ticket,
			});
			stubCurrentUser(TEST_USER_WITH_ACCESS);
		});

		test('it renders create button when there are no meetings', async function (assert) {
			this.server.emptyZoomCommunications = true;
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			assert.ok(
				meetingsListWidget.createMeetingButton.isVisible,
				'Create meeting button is visible'
			);
			assert.notOk(
				meetingsListWidget.moreMeetingsButton.isVisible,
				'More meetings button is not rendered'
			);
			assert.notOk(
				meetingsListWidget.newMeetingButton.isVisible,
				'New meeting is not rendered'
			);
		});

		test('Create a meeting works', async function (assert) {
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			assert.ok(
				meetingsListWidget.createMeetingButton.isVisible,
				'Create meeting button is visible'
			);
			const successFlash = spyFlashMessage('success');
			const EXPECTED_CREATE_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.meeting.create_success_message'
			);
			await meetingsListWidget.createMeetingButton.click();
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_CREATE_TOASTER_MSG),
				'Should show create success'
			);
			assert.equal(
				meetingsListWidget.meetingsList.length,
				1,
				'Created Meeting is rendered'
			);
		});

		test('it renders meetings list', async function (assert) {
			this.server.createList('communication', 2, 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			assert.notOk(
				meetingsListWidget.createMeetingButton.isVisible,
				'Create meeting button is not rendered'
			);
			assert.notOk(
				meetingsListWidget.moreMeetingsButton.isVisible,
				'More meetings button is not rendered'
			);
			assert.ok(
				meetingsListWidget.newMeetingButton.isVisible,
				'New meeting is visible'
			);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			assert.ok(firstMeeting.meetingUrl, 'Url rendered');
			assert.ok(firstMeeting.meetingId, 'Meeting id rendered');
			assert.ok(firstMeeting.meetingPassword, 'password rendered');
		});

		test('Copying meeting details works', async function (assert) {
			this.server.create('communication', 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			const successFlash = spyFlashMessage('success');
			const EXPECTED_COPY_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.meeting.copy_success_message'
			);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			await firstMeeting.moreActionsButton.click();
			triggerCopySuccess(firstMeeting.meetingActionsDropdown.copyButton);
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_COPY_TOASTER_MSG),
				'Should show copy success'
			);
		});

		test('Deleting a meeting works', async function (assert) {
			this.server.create('communication', 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			const successFlash = spyFlashMessage('success');
			assert.equal(
				meetingsListWidget.meetingsList.length,
				1,
				'Should render 1 meetings initially'
			);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			await firstMeeting.moreActionsButton.click();
			const EXPECTED_DELETE_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.meeting.delete_success_message'
			);
			await firstMeeting.meetingActionsDropdown.deleteButton.click();
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_DELETE_TOASTER_MSG),
				'Should show delete success'
			);
			assert.equal(
				meetingsListWidget.meetingsList.length,
				0,
				'One meeting should be removed after deletion'
			);
		});

		test('it does not render delete button for a user without privilege', async function (assert) {
			stubCurrentUser(TEST_USER_WITHOUT_ACCESS);
			this.server.create('communication', 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			await firstMeeting.moreActionsButton.click();
			assert.notOk(
				firstMeeting.meetingActionsDropdown.deleteButton.isVisible,
				'Delete button is not visible'
			);
		});

		test('it renders meetings list on all meetings list modal', async function (assert) {
			this.server.createList('communication', 10, 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			await meetingsListWidget.moreMeetingsButton.click();
			assert.ok(allMeetingsModal.isVisible, 'Side model is visible');
			assert.ok(await allMeetingsModal.modalTitle, 'Model title is visible');
			assert.equal(
				allMeetingsModal.meetingsList.length,
				10,
				'All meetings are rendered'
			);
			assert.ok(
				allMeetingsModal.newMeetingButton.isVisible,
				'New meeting is rendered'
			);
		});

		test('creating a meeting works on all meetings list modal', async function (assert) {
			this.server.createList('communication', 10, 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			await meetingsListWidget.moreMeetingsButton.click();
			assert.ok(allMeetingsModal.isVisible, 'Side model is visible');
			assert.equal(
				allMeetingsModal.meetingsList.length,
				10,
				'All meetings are rendered'
			);
			assert.ok(
				allMeetingsModal.newMeetingButton.isVisible,
				'New meeting is rendered'
			);
			const successFlash = spyFlashMessage('success');
			const EXPECTED_CREATE_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.meeting.create_success_message'
			);
			await allMeetingsModal.newMeetingButton.click();
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_CREATE_TOASTER_MSG),
				'Should show create success'
			);
			assert.equal(
				allMeetingsModal.meetingsList.length,
				11,
				'Created Meeting is rendered'
			);
		});

		test('Deleting a meeting works on all meetings list modal', async function (assert) {
			this.server.createList('communication', 10, 'withZoom');
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			await meetingsListWidget.moreMeetingsButton.click();
			assert.ok(allMeetingsModal.isVisible, 'Side model is visible');
			const successFlash = spyFlashMessage('success');
			assert.equal(
				allMeetingsModal.meetingsList.length,
				10,
				'Should render 10 meetings initially'
			);
			const firstMeeting = allMeetingsModal.meetingsList[0];
			await firstMeeting.moreActionsButton.click();
			const EXPECTED_DELETE_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.meeting.delete_success_message'
			);
			await firstMeeting.meetingActionsDropdown.deleteButton.click();
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_DELETE_TOASTER_MSG),
				'Should show delete success'
			);
			assert.equal(
				allMeetingsModal.meetingsList.length,
				9,
				'One meeting should be removed after deletion'
			);
		});

		test('Creating a meeting should fail when meetings limit is exceed', async function (assert) {
			const intlService = this.owner.lookup('service:intl');
			intlService.exists = sinon.stub().returns(true);
			this.server.createList(
				'communication',
				MEETINGS_LIMIT['meetings_limit_exceeded'],
				'withZoom'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			assert.ok(
				meetingsListWidget.newMeetingButton.isVisible,
				'New meeting button is visible'
			);
			const errorFlash = spyFlashMessage('danger');
			let EXPECTED_LIMIT_EXCEED_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.errors.meetings_limit_exceeded',
				{
					meetingLimit: MEETINGS_LIMIT['meetings_limit_exceeded'],
				}
			);
			await meetingsListWidget.newMeetingButton.click();
			assert.ok(
				intlService.exists.calledWith(
					'fs.communications.zoom.errors.meetings_limit_exceeded'
				),
				'intl exists was called with correct key'
			);
			assert.ok(
				errorFlash.calledOnceWithExactly(EXPECTED_LIMIT_EXCEED_TOASTER_MSG),
				'Should show create meeting limit exceed'
			);
		});

		test('Creating a meeting should fail when live meetings limit is exceeded', async function (assert) {
			const intlService = this.owner.lookup('service:intl');
			intlService.exists = sinon.stub().returns(true);
			this.server.createList(
				'communication',
				MEETINGS_LIMIT['live_meetings_limit_exceeded'],
				{ metaStatus: 'started' },
				'withZoom'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			assert.ok(
				meetingsListWidget.newMeetingButton.isVisible,
				'New meeting button is visible'
			);
			const errorFlash = spyFlashMessage('danger');
			let EXPECTED_LIVE_LIMIT_EXCEED_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.errors.live_meetings_limit_exceeded',
				{
					meetingLimit: MEETINGS_LIMIT['live_meetings_limit_exceeded'],
				}
			);
			await meetingsListWidget.newMeetingButton.click();
			assert.ok(
				intlService.exists.calledWith(
					'fs.communications.zoom.errors.live_meetings_limit_exceeded'
				),
				'intl exists was called with correct key'
			);
			assert.ok(
				errorFlash.calledOnceWithExactly(
					EXPECTED_LIVE_LIMIT_EXCEED_TOASTER_MSG
				),
				'Should show create meeting limit exceed'
			);
		});

		test('Updates available functionality works', async function (assert) {
			this.server.createList('communication', 5, 'withZoom');
			const detailsPageCommunicationsRts = this.owner.lookup(
				'service:sockets.details-page-communications-rts'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			detailsPageCommunicationsRts.messageHandler(
				NOTIFICATIONS.zoom_meetings_updates
			);
			await settled();
			let EXPECTED_NOTIFICATION_MSG = this.intl.t(
				'fs.communications.zoom.meeting.refresh_message',
				{
					count: 1,
				}
			);
			assert.strictEqual(
				meetingsListWidget.notification.refreshButtonLabel,
				EXPECTED_NOTIFICATION_MSG,
				'Notification refresh button label visible with count 1'
			);
			assert.ok(
				meetingsListWidget.notification.refreshButton.isVisible,
				'Notification refresh button is visible'
			);
			detailsPageCommunicationsRts.messageHandler(
				NOTIFICATIONS.zoom_meetings_updates
			);
			await settled();
			let EXPECTED_NOTIFICATION_COUNT_INCREASED = this.intl.t(
				'fs.communications.zoom.meeting.refresh_message',
				{
					count: 2,
				}
			);
			assert.strictEqual(
				meetingsListWidget.notification.refreshButtonLabel,
				EXPECTED_NOTIFICATION_COUNT_INCREASED,
				'Notification refresh button label visible with count 2'
			);
			await meetingsListWidget.notification.refreshButton.click();
			assert.notOk(
				meetingsListWidget.notification.refreshButton.isVisible,
				'Notification refresh button is not visible'
			);
		});

		test('Close button in Updates available pill works', async function (assert) {
			this.server.createList('communication', 5, 'withZoom');
			let detailsPageCommunicationsRts = this.owner.lookup(
				'service:sockets.details-page-communications-rts'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			detailsPageCommunicationsRts.messageHandler(
				NOTIFICATIONS.zoom_meetings_updates
			);
			await settled();
			assert.ok(
				meetingsListWidget.notification.closeButton.isVisible,
				'Notification close button is visible'
			);
			await meetingsListWidget.notification.closeButton.click();
			assert.notOk(
				meetingsListWidget.notification.closeButton.isVisible,
				'Notification close button is not visible'
			);
		});

		test('Ended meeting render', async function (assert) {
			this.moment = this.owner.lookup('service:moment');
			this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
			const format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
			this.server.createList(
				'communication',
				1,
				{ metaStatus: 'ended' },
				'withZoom'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			const EXPECTED_ENDED_MEETING_MSG = this.intl.t(
				'fs.communications.zoom.meeting_ended'
			);
			assert.strictEqual(
				firstMeeting.meetingEndedMessage,
				EXPECTED_ENDED_MEETING_MSG,
				'Ended message rendered'
			);
			assert.ok(firstMeeting.meetingEndedTime, 'Ended time rendered');
			assert.equal(
				firstMeeting.meetingEndedTime,
				TimeUtil.formatDate(
					this.server.db.communicationChannels[0]?.metaInfo?.start_time,
					format,
					this.moment
				),
				'Ended time rendered'
			);
			assert.ok(
				firstMeeting.viewTranscript.isVisible,
				'Transcript icon rendered'
			);
		});

		test('Importing transcripts works', async function (assert) {
			agentSearchStub(this);
			communicationPreviewStub(this);
			this.server.createList(
				'communication',
				1,
				{ metaStatus: 'ended' },
				'withZoom'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom 
				@source = {{this.source}}/>`);
			const firstMeeting = meetingsListWidget.meetingsList[0];
			assert.ok(
				firstMeeting.transcriptIcon.isVisible,
				'Transcript icon rendered'
			);
			await firstMeeting.transcriptIcon.click();
			assert.ok(communicationImportModal.isVisible, 'Side model is visible');
			let EXPECTED_HEADER_MSG = this.intl.t(
				'fs.collaborate.collab_widget.import.zoom.meeting_transcripts'
			);
			assert.strictEqual(
				communicationImportModal.header.title,
				EXPECTED_HEADER_MSG,
				'Header is correct'
			);

			let EXPECTED_HEADER_CAPTION_MSG = this.intl.t(
				'fs.collaborate.collab_widget.import.zoom.add_zoom_note'
			);
			assert.strictEqual(
				communicationImportModal.header.caption,
				EXPECTED_HEADER_CAPTION_MSG,
				'Header caption is correct'
			);
			let EXPECTED_TITLE_MSG = this.intl.t(
				'fs.collaborate.collab_widget.import.zoom.additional_message_title'
			);
			assert.strictEqual(
				communicationImportModal.communicationMessageTitle.titleHeader,
				EXPECTED_TITLE_MSG,
				'Additional message  header rendered correctly'
			);
			await waitFor('.froala-editor-container');
			await communicationImportModal.communicationMessageTitle.fillTitle(
				MOCK_ZOOM_PREVIEW_DATA.title
			);
			assert.equal(
				communicationImportModal.communicationMessageTitle.titleValue,
				MOCK_ZOOM_PREVIEW_DATA.title,
				'Communication title Added'
			);
			await communicationImportModal.notifyEmailsDropdown.openDropdown();
			await communicationImportModal.notifyEmailsDropdown.searchFillIn('Test');
			let firstOption =
				communicationImportModal.notifyEmailsDropdown.options.objectAt(0);
			await firstOption.select();
			assert.equal(
				communicationImportModal.notifyEmailsDropdown.selectedFieldVal,
				`${MOCK_USER_DETAILS[0].value} <${MOCK_USER_DETAILS[0].id}>`,
				'Notify email is selected'
			);
			await selectChoose(
				communicationPreviewModal.noteType.chooseNoteType,
				NOTE_TYPES[1].id
			);
			assert.equal(
				communicationPreviewModal.noteType.selectedNoteType,
				NOTE_TYPES[1].label,
				'Selected public note'
			);
			assert.equal(
				communicationPreviewModal.previewContent,
				MOCK_ZOOM_PREVIEW_DATA.previewContent,
				'Communication preview content is rendered'
			);
			assert.ok(
				communicationImportModal.addNoteButton.isVisible,
				'Add note button is visible'
			);
			const successFlash = spyFlashMessage('success');
			const EXPECTED_CREATE_TOASTER_MSG = this.intl.t(
				'fs.tickets.conversations.note_success_msg'
			);
			await communicationImportModal.addNoteButton.click();
			assert.ok(
				successFlash.calledOnceWithExactly(EXPECTED_CREATE_TOASTER_MSG),
				'Should add note success'
			);
			assert.notOk(communicationImportModal.isVisible, 'Side model is closed');
		});
	}
);
