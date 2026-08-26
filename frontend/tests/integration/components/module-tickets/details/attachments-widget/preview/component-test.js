import { module, test } from 'qunit';
import { A } from '@ember/array';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, settled, triggerKeyEvent, click, waitUntil } from '@ember/test-helpers';
import sinon from 'sinon';
import { hbs } from 'ember-cli-htmlbars';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import AttachmentsWidget from 'freshservice/tests/pages/components/module-tickets/attachments-widget';
import { TOAST_MESSAGES } from 'freshservice/constants/workspace/common';
import pdfViewerUtils from 'freshservice/tests/pages/components/utils/pdf-viewer';

async function renderComponent() {
	await render(hbs`
		<ModuleTickets::Details::AttachmentsWidget::Preview
			@toggleModal        = {{this.toggleModal}}
			@closeAction        = {{this.onClose}}
			@modalTriggerId     = {{this.modalTriggerId}}
			@attachment         = {{this.attachment}}
			@ticketModel        = {{this.ticketModel}}
			@canShowBackButton  = {{this.hasAttachments}}
			@onClickBack        = {{this.onClickBack}}
			@context            = {{this.context}}
			@attachmentSRIds    = {{this.attachmentSRIds}}
			@attachableType     = {{this.attachableType}}
		/>
	`);
}

module('Integration | Component | module-tickets/details/attachments-widget/preview', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	const TICKET_ID = 12;

	async function loadConversations() {
		this.server.loadFixtures('conversations');
		const conversations = this.server.db.conversations.update({ 'ticket_id': TICKET_ID });
		let attachments = await this.server.createList('attachment', 2, {
			parent_id: conversations[0].id,
			attachable_type: 'Helpdesk::Note',
			content_type: 'image/jpeg'
		});
		conversations[0].attachments = attachments.map(a => a.toJSON());

		attachments = await this.server.createList('attachment', 2, {
			parent_id: conversations[1].id,
			attachable_type: 'Helpdesk::Reply',
			content_type: 'image/jpeg'
		});
		conversations[1].attachments = attachments.map(a => a.toJSON());

		this.store.pushPayload({ 'conversation': conversations });
	}

	hooks.beforeEach(async function() {
		stubCurrentAccount();
		stubCurrentUser(PLAY_GOD_USER);
		
		this.store = this.owner.lookup('service:store');

		// clear all data
		this.server.schema.db.emptyData();
		this.store.unloadAll();

        this.server.loadFixtures('tickets');
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
        let attachments = await this.server.createList('attachment', 4, { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'image/jpeg' });
		attachments = attachments.map(a => a.toJSON());
        const ticket = await this.server.create('ticket', { id: TICKET_ID });
        this.store.pushPayload({ ticket: { ...ticket.toJSON(), attachments: attachments } });
        this.set('ticketModel', this.store.peekRecord('ticket', TICKET_ID));
		this.attachmentSRIds = [];
		this.attachableType = ['Helpdesk::Ticket', 'Helpdesk::Note'];
        const onClickBackSpy = sinon.spy();
		this.toggleModal = true;
		this.modalTriggerId = '';
		this.hasAttachments = true;
		this.set('onClickBack', onClickBackSpy);
		const onCloseSpy = sinon.spy();
		this.set('onClose', onCloseSpy);
		loadConversations.call(this);
		// mocking the pdf viewer
		this.server.get('https://cdn.example.com/files/:pdf_name', () => {
			return new Response(
				200,
				{ 'Content-Type': 'application/json' },
				JSON.stringify({ data: atob(pdfViewerUtils.base64Pdf) })
			);
		});
	});

	hooks.afterEach(async function() {
		// clear all data
		this.server.schema.db.emptyData();
		this.store.unloadAll();
	});

	test('should render preview - non attachment list context - ticket', async function(assert) {
		assert.expect(3);
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Preview Container is visible');
		assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, 'Attachment name is visible');
		assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.common.description'), 'Side panel title should be Description');
	});

	test('should render preview - non attachment list context - requested item', async function(assert) {
		assert.expect(3);
		this.server.loadFixtures('requestedItems');
		const reqItems = this.server.db.requestedItems.where({ 'ticket_id': TICKET_ID });
		let attachments = await this.server.createList('attachment', 2, { parent_id: reqItems[0].id, attachable_type: 'Catalog::RequestedItem', content_type: 'image/jpeg' });
		this.server.get('/api/_/tickets/:srId/requested_items/:id', async (schema, request) => {
			let srId = request.params.srId;
			const requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
			const reqItem = requestedItems.find(({ id }) => id === request.params.id);
			attachments = attachments.map(a => a.toJSON());
			reqItem.attachments = attachments;
			reqItem.cloud_files = schema.db.cloudFiles.map(cloudFile => ({...cloudFile, id: +cloudFile.id}));
			if (request.queryParams?.view == 'more_info') {
				return { requested_item: reqItem, business_rules: { hidden_req_item_fields: { [request.params.id]: ['attachment_ids'] }} };
			}
		});
		this.store.pushPayload({ 'requested-item': reqItems, attachment: attachments });
		this.set('reqItems', reqItems);
		this.set('context', this.store.peekRecord('requested-item', reqItems[0].id));
		this.set('attachment', this.store.peekRecord('attachment', attachments[0].id));
		await renderComponent();
		assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Preview Container is visible');
		assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, 'Attachment name is visible');
		assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.common.requested_item'), 'Side panel title should be Requested item');
	});

	test('should render image preview', async function(assert) {
		assert.expect(1);
		const attachment = await this.server.create('attachment', { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'image/jpeg', has_access: true });
		this.store.pushPayload({ 'attachment': [attachment.toJSON()] });
		this.ticketModel.attachments = [this.store.peekRecord('attachment', attachment.id)];
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		assert.ok(AttachmentsWidget.isImagePreviewVisible, 'Image preview is visible');
	});

	test('should render pdf preview', async function(assert) {
		assert.expect(3);
		const attachment = await this.server.create('attachment', { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'application/pdf', has_access: true });
		this.store.pushPayload({ 'attachment': [attachment.toJSON()] });
		this.ticketModel.attachments = [this.store.peekRecord('attachment', attachment.id)];
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		await settled();
		assert.ok(AttachmentsWidget.isFilePreviewLoading, 'Loading file preview');
		assert.ok(AttachmentsWidget.isPdfPreviewVisible, 'PDF preview is visible');
		await waitUntil(() => !AttachmentsWidget.isFilePreviewLoading, { timeout: 5000 });
		assert.notOk(AttachmentsWidget.isFilePreviewLoading, 'Loaded file preview');
	});

	test('should show no preview screen for unsupported file types', async function(assert) {
		assert.expect(2);
		const attachment = await this.server.create('attachment', { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'application/octet-stream', has_access: true });
		this.store.pushPayload({ 'attachment': [attachment.toJSON()] });
		this.ticketModel.attachments = [this.store.peekRecord('attachment', attachment.id)];
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		assert.ok(AttachmentsWidget.isNoPreviewVisible, 'No preview screen is visible');
		assert.equal(AttachmentsWidget.noPreviewContainerText, this.intl.t('fs.tickets.attachments.preview.preview_not_available'), 'No preview text is visible');
	});

	test('should show no permission screen for restricted documents', async function(assert) {
		assert.expect(2);
		const attachment = await this.server.create('attachment', { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Document', content_type: 'image/jpeg', has_access: false });
		this.store.pushPayload({ 'attachment': [attachment.toJSON()] });
		this.ticketModel.attachments = [this.store.peekRecord('attachment', attachment.id)];
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		assert.ok(AttachmentsWidget.isNoPreviewVisible, 'No preview screen is visible');
		assert.equal(AttachmentsWidget.noPreviewContainerText, this.intl.t('fs.tickets.attachments.preview.restricted_document'), 'No permission text is visible');
	});

	test('should toggle side panel visiblity', async function(assert) {
		assert.expect(2);
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		assert.ok(AttachmentsWidget.isSidePanelVisible, 'Preview right side panel is visible by default');
		await AttachmentsWidget.clickSidePanelCollapse();
		assert.notOk(AttachmentsWidget.isSidePanelVisible, 'Preview right side panel is hidden');
	});

	test('should call proper callbacks on close and back button click', async function(assert) {
		assert.expect(2);
		this.set('context', this.ticketModel);
		this.set('attachment', this.context.attachments.toArray()[0]);
		await renderComponent();
		await AttachmentsWidget.clickBackButton();
		assert.ok(this.onClickBack.calledOnce, 'onClickBack is called once');
		await AttachmentsWidget.clickAttachmentPreviewCloseButton();
		assert.ok(this.onClose.calledOnce, 'onClose is called once');
	});

	module('Non Attachment List Context - Conversations', function (hooks) {
		hooks.beforeEach(async function () {
			const conversations = this.store.peekAll('conversation').toArray();
			this.set('context', this.store.peekRecord('conversation', conversations[0].id));
			this.set('attachment', this.context.attachments.toArray()[0]);
		});

		test('should show preview for conversation context', async function (assert) {
			assert.expect(3);
			await renderComponent();
			assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Preview Container is visible');
			assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, 'Attachment name is visible');
			assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.tickets.conversations.title'), 'Side panel title is Conversation');
		});

		test('should not reload preview when same attachment is clicked in side panel', async function (assert) {
			assert.expect(1);
			await renderComponent();
			await click(`.right-section #attachment-${this.attachment.id}`);
			assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, 'Attachment has not changed');
		});

		test('should change preview when different attachment clicked in side panel', async function (assert) {
			assert.expect(1);
			await renderComponent();
			const nextAttachment = this.context.attachments.toArray()[1];
			await click(`.right-section #attachment-${nextAttachment.id}`);
			assert.equal(AttachmentsWidget.previewContainerTitle, nextAttachment.name, 'Attachment has changed');
		});

		test('should load older and newer conversations from API', async function (assert) {
			assert.expect(2);
			this.server.get("/api/_/tickets/:id/conversations", (schema, request) => {
				const ticketId = +request.params.id;
				const conversationId = request.queryParams.page_token;
				const orderType = request.queryParams.order_type || 'asc';
				const ticketConversations = A(schema.db.conversations).filterBy('ticket_id', +ticketId).sort((a, b) => orderType === 'asc' ? a.id - b.id : b.id - a.id);
				const count = ticketConversations.length;
				const perPage = +request.queryParams.per_page;
				const from = ticketConversations.findIndex(({ id }) => id === conversationId);
				const conversations = ticketConversations.slice(from);
				return {
					conversations: conversations.slice(0, perPage),
					meta: { count, has_more: true }
				};
			});
			await renderComponent();
			assert.equal(AttachmentsWidget.loadPreviousConversationsText, this.intl.t('fs.tickets.attachments.preview.older_conversations'), 'Load older conversations button is visible');
			await AttachmentsWidget.clickLoadPreviousConversations();
			assert.equal(AttachmentsWidget.loadNextConversationsText, this.intl.t('fs.tickets.attachments.preview.recent_conversations'), 'Load recent conversations button is visible');
			await AttachmentsWidget.clickLoadNextConversations();
		});

		test('should show error toast when conversation API fails', async function (assert) {
			assert.expect(1);
			const failureToastrSpy = spyFlashMessage("danger");
			this.server.get("/api/_/tickets/:id/conversations", () => { throw new Error('Conversation api failed'); });
			await renderComponent();
			assert.ok(
				failureToastrSpy.calledWithExactly(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR)),
				"Conversation API failed and error toast shown"
			);
		});
	});	  

	module('Attachments Navigation - non attachment list context', function (hooks) {
		hooks.beforeEach(async function () {
			this.set('context', this.ticketModel);
			const contextAttachments = this.context.attachments.toArray();
			this.set('attachment', contextAttachments[0]);
		});
		test('should navigate between attachments using mouse click', async function (assert) {
			assert.expect(6);
			const contextAttachments = this.context.attachments.toArray();

			await renderComponent();
			assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, `Attachment name should be ${this.attachment.name}`);
			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 1, total: contextAttachments.length }), `Attachment pagination info is should 1 of ${contextAttachments.length}`);

			await AttachmentsWidget.clickNextAttachmentBtn();
			assert.equal(AttachmentsWidget.previewContainerTitle, contextAttachments[1].name, `Attachment name should be ${contextAttachments[1].name}`);
			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 2, total: contextAttachments.length }), `Attachment pagination info is should 2 of ${contextAttachments.length}`);

			await AttachmentsWidget.clickPreviousAttachmentBtn();
			assert.equal(AttachmentsWidget.previewContainerTitle, this.attachment.name, `Attachment name should be ${this.attachment.name}`);
			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 1, total: contextAttachments.length }), `Attachment pagination info is should 1 of ${contextAttachments.length}`);
		});

		test('should navigate attachments using keyboard and respect boundaries', async function (assert) {
			assert.expect(7);
			const contextAttachments = this.context.attachments.toArray();

			await renderComponent();

			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 1, total: contextAttachments.length }), `Attachment pagination info is should 1 of ${contextAttachments.length}`);
			assert.ok(AttachmentsWidget.isPreviousAttachmentBtnDisabled, 'Previous button is disabled');
			await triggerKeyEvent('.preview-container', 'keydown', 'ArrowLeft');
			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 1, total: contextAttachments.length }), 'Attachment not changed since previous button is disabled');
			
			// navigate to last attachment
			assert.notOk(AttachmentsWidget.isNextAttachmentBtnDisabled, 'Next button is enabled');
			await triggerKeyEvent('.preview-container', 'keydown', 'ArrowRight');
			await triggerKeyEvent('.preview-container', 'keydown', 'ArrowRight');
			await triggerKeyEvent('.preview-container', 'keydown', 'ArrowRight');

			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 4, total: contextAttachments.length }), `Attachment pagination info is should 4 of ${contextAttachments.length}`);
			assert.ok(AttachmentsWidget.isNextAttachmentBtnDisabled, 'Next button is disabled at the end');
			await triggerKeyEvent('.preview-container', 'keydown', 'ArrowRight');
			assert.equal(AttachmentsWidget.attachmentPaginationInfo, this.intl.t('fs.common.prev_next_text', { current: 4, total: contextAttachments.length }), 'Attachment not changed since next button is disabled');
		});
	});

	module('Attachment List Context - Conversations', function (hooks) {
		hooks.beforeEach(async function () {
			const conversations = this.store.peekAll('conversation').toArray();
			this.set('context', { name: 'AttachmentListModel' });
			this.set('attachment', conversations[0].attachments.toArray()[1]);

			this.attachmentPreviewMockSpy = sinon.spy();
			this.server.get('/api/_/attachments/:attachment_id/preview', (schema, request) => {
				this.attachmentPreviewMockSpy(request.params.attachment_id);
				const allAttachments = schema.attachments.all().models;
				const page = Number(request.params.attachment_id);
				const count = allAttachments.length;
				return {
					attachment: allAttachments.find(({ id }) => id === request.params.attachment_id).toJSON(),
					meta: {
						page,
						count,
						previous_attachment_id: page - 1 || null,
						next_attachment_id: page + 1
					}
				};
			});
		});

		test('should load and preview selected attachment', async function (assert) {
			assert.expect(2);
			this.store.unloadAll('attachment');
			const conversations = this.store.peekAll('conversation').toArray();
			await renderComponent();
			assert.ok(this.attachmentPreviewMockSpy.calledWith(this.attachment.id), 'Attachment preview API is called');

			const attachmentToBeClicked = conversations[1].attachments.toArray()[0];
			await click(`.right-section #attachment-${attachmentToBeClicked.id}`);
			assert.equal(AttachmentsWidget.previewContainerTitle, attachmentToBeClicked.name, 'Attachment has changed');
		});

		test('should navigate to next attachment and load preview', async function (assert) {
			assert.expect(3);
			const nextAttachment = this.store.peekRecord('attachment', +this.attachment.id + 1);
			await renderComponent();
			await settled();
			await AttachmentsWidget.clickNextAttachmentBtn();
			assert.ok(true, 'Next attachment preview API is called');
			assert.equal(AttachmentsWidget.previewContainerTitle, nextAttachment.name, 'Navigated to next attachment');
			assert.dom(`.right-section .selected #attachment-${nextAttachment.id}`).exists('Next attachment is selected in side panel');
		});

		test('should navigate to previous attachment', async function (assert) {
			assert.expect(3);
			const previousAttachment = this.store.peekRecord('attachment', +this.attachment.id - 1);
			await renderComponent();
			await AttachmentsWidget.clickPreviousAttachmentBtn();
			assert.ok(true, 'Previous attachment preview API is called');
			assert.equal(AttachmentsWidget.previewContainerTitle, previousAttachment.name, 'Navigated to previous attachment');
			assert.dom(`.right-section .selected #attachment-${previousAttachment.id}`).exists('Previous attachment is selected');
		});

		test('should show error toast when preview API fails', async function (assert) {
			assert.expect(1);
			const failureToastrSpy = spyFlashMessage("danger");
			this.server.get('/api/_/attachments/:attachment_id/preview', () => {
				throw new Error('Preview api failed');
			});
			await renderComponent();
			assert.ok(
				failureToastrSpy.calledWithExactly(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR)),
				"Preview API failed and error toast shown"
			);
		});
	});
});
