import sinon from 'sinon';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { selectChoose } from 'ember-power-select/test-support';
import { communicationImportModal } from 'freshservice/tests/pages/components/app-components/collab-widget/communication-import';
import { communicationPreviewModal } from 'freshservice/tests/pages/components/app-components/collab-widget/tools/zoom/communication-preview';
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import { pluralize } from 'ember-inflector';
import Response from 'ember-cli-mirage/response';
import {
	MOCK_ZOOM_COMMUNICATION_DETAILS,
	MOCK_ZOOM_PREVIEW_DATA,
} from 'freshservice/mirage/constants/communication-import';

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

const addNoteStubError = (context) => {
	const sourceId = context.source.id;
	const sourceType = context.source.constructor.modelName;
	const pluralizedSourceType = pluralize(sourceType);
	context.server.post(
		`/api/_/${pluralizedSourceType}/${sourceId}/communication-note`,
		() => {
			return new Response(500, {}, {});
		}
	);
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
	'Integration | Component | AppComponents | CollabWidget | communicationImport',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		hooks.beforeEach(function () {
			this.store = this.owner.lookup('service:store');
			this.intl = this.owner.lookup('service:intl');
			const ticket = this.store.createRecord('ticket', {
				id: 1,
				workspaceId: workspaceData[0].workspace.id,
			});
			const communication = this.store.createRecord('communication', {
				id: '1',
			});
			const communicationChannel = this.store.createRecord(
				'communication-channel',
				{
					id: '10',
					metaInfo: { meeting_id: '123' },
				}
			);
			communication.communicationChannels = [communicationChannel];
			this.setProperties({
				appKey: 'zoom',
				source: ticket,
				communication,
				updateConversationList: sinon.stub(),
				closeImportCommunicationModal: sinon.stub(),
			});
		});

		test('it renders communications import', async function (assert) {
			agentSearchStub(this);
			communicationPreviewStub(this);
			await render(hbs`<AppComponents::CollabWidget::CommunicationImport @appKey="zoom"
				@communication={{this.communication}} @source={{this.source}}
				@toggleModal={{true}} @updateConversationList={{this.updateConversationList}}
				@closeImportCommunicationModal={{this.closeImportCommunicationModal}} />`);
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
				'communication preview content is rendered'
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
		});

		test('Add note fails', async function (assert) {
			agentSearchStub(this);
			addNoteStubError(this);
			communicationPreviewStub(this);
			await render(hbs`<AppComponents::CollabWidget::CommunicationImport @appKey="zoom"
				@communication={{this.communication}} @source={{this.source}}
				@toggleModal={{true}} @updateConversationList={{@updateConversationList}}
				@closeImportCommunicationModal={{this.closeImportCommunicationModal}} />`);
			assert.ok(communicationImportModal.isVisible, 'Side model is visible');
			assert.ok(
				communicationImportModal.addNoteButton.isVisible,
				'Add note button is visible'
			);
			const errorFlash = spyFlashMessage('danger');
			const EXPECTED_ERROR_TOASTER_MSG = this.intl.t(
				'fs.communications.zoom.errors.communication_add_note_failed'
			);
			await communicationImportModal.addNoteButton.click();
			assert.ok(
				errorFlash.calledOnceWithExactly(EXPECTED_ERROR_TOASTER_MSG),
				'Add note fails'
			);
			await communicationImportModal.cancelButton.click();
			assert.notOk(communicationImportModal.isVisible, 'Side model is closed');
		});
	}
);
