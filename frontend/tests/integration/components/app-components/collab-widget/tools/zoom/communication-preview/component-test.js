import sinon from 'sinon';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { selectChoose } from 'ember-power-select/test-support';
import { communicationPreviewModal } from 'freshservice/tests/pages/components/app-components/collab-widget/tools/zoom/communication-preview';
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { NOTE_TYPES } from 'freshservice/constants/tickets/conversation';
import { APP_LIST } from 'freshservice/constants/collaboration';
import Response from 'ember-cli-mirage/response';
import {
	MOCK_ZOOM_COMMUNICATION_DETAILS,
	MOCK_ZOOM_PREVIEW_DATA,
} from 'freshservice/mirage/constants/communication-import';

const ZOOM_APP = { ...APP_LIST.find((app) => app.key === 'zoom') };

const communicationPreviewStub = (context) => {
	context.server.get(
		MOCK_ZOOM_COMMUNICATION_DETAILS.attachments[0].attachment_url,
		() => {
			return MOCK_ZOOM_PREVIEW_DATA.previewContent;
		}
	);
};

const communicationPreviewStubError = (context) => {
	context.server.get(
		MOCK_ZOOM_COMMUNICATION_DETAILS.attachments[0].attachment_url,
		() => {
			return new Response(500, {}, {});
		}
	);
};

module(
	'Integration | Component | AppComponents | CollabWidget | communicationPreview',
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
				communicationImportDetails: ZOOM_APP.communicationImportDetails,
				source: ticket,
				communication,
				noteTypes: NOTE_TYPES,
				selectedNoteType: NOTE_TYPES[0],
				loadTranscript: { isRunning: false },
				onNoteTypeChange: (noteType) => {
					this.set('selectedNoteType', noteType);
				},
			});
		});

		test('it renders communication preview', async function (assert) {
			communicationPreviewStub(this);
			const originalCreateElement = document.createElement;
			this.anchorClickSpy = sinon.spy();
			const anchorStub = document.createElement('a');
			anchorStub.click = this.anchorClickSpy;

			sinon.stub(document, 'createElement').callsFake((tagName) => {
				if (tagName === 'a') {
					return anchorStub;
				}
				return originalCreateElement.call(document, tagName);
			});
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom::CommunicationPreview
				@communicationImportDetails={{this.communicationImportDetails}}
				@noteTypes={{this.noteTypes}}
				@selectedNoteType={{this.selectedNoteType}}
				@onNoteTypeChange={{this.onNoteTypeChange}}
				@communication={{this.communication}}
				@source={{this.source}} />`);

			await selectChoose(
				communicationPreviewModal.noteType.chooseNoteType,
				NOTE_TYPES[1].id
			);
			assert.equal(
				communicationPreviewModal.noteType.selectedNoteType,
				NOTE_TYPES[1].label,
				'Selected public note'
			);

			assert.ok(
				communicationPreviewModal.downloadCommunicationLink.isVisible,
				'Download communication link is visible'
			);
			await communicationPreviewModal.downloadCommunicationLink.click();
			assert.ok(
				this.anchorClickSpy.calledTwice,
				'Each communication link was clicked'
			);

			assert.equal(
				communicationPreviewModal.previewContent,
				MOCK_ZOOM_PREVIEW_DATA.previewContent,
				'Communication content is rendered'
			);
			sinon.restore();
		});

		test('communications not available', async function (assert) {
			this.server.get(
				'/api/_/tickets/:ticketId/communications/zoom/:id/attachments',
				(schema, request) => {
					if (request.queryParams.type === 'transcript') {
						return {};
					}
				}
			);
			communicationPreviewStub(this);
			const errorFlash = spyFlashMessage('danger');
			const EXPECTED_ERROR_TOASTER_MSG = this.intl.t(
				'fs.collaborate.collab_widget.import.zoom.errors.failed_to_get_communications'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom::CommunicationPreview
				@communicationImportDetails={{this.communicationImportDetails}}
				@noteTypes={{this.noteTypes}}
				@selectedNoteType={{this.selectedNoteType}}
				@onNoteTypeChange={{this.onNoteTypeChange}}
				@communication={{this.communication}}
				@source={{this.source}} />`);
			assert.ok(
				errorFlash.calledOnceWithExactly(EXPECTED_ERROR_TOASTER_MSG),
				'Communications not available'
			);
		});

		test('Preview communication fails', async function (assert) {
			communicationPreviewStubError(this);
			const errorFlash = spyFlashMessage('danger');
			const EXPECTED_ERROR_TOASTER_MSG = this.intl.t(
				'fs.collaborate.collab_widget.import.zoom.errors.communication_preview_failed'
			);
			await render(hbs`<AppComponents::CollabWidget::Tools::Zoom::CommunicationPreview
				@communicationImportDetails={{this.communicationImportDetails}}
				@noteTypes={{this.noteTypes}}
				@selectedNoteType={{this.selectedNoteType}}
				@onNoteTypeChange={{this.onNoteTypeChange}}
				@communication={{this.communication}}
				@source={{this.source}} />`);
			await waitUntil(() => errorFlash.calledOnce, {
				timeout: 100,
			});
			assert.ok(
				errorFlash.calledOnceWithExactly(EXPECTED_ERROR_TOASTER_MSG),
				'Preview communication fails'
			);
		});
	}
);
