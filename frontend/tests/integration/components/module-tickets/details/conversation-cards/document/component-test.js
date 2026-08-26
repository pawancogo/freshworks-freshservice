import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, triggerEvent } from '@ember/test-helpers';
import { tick } from 'freshservice/tests/lib/utils';
import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { run } from '@ember/runloop';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import Response from "ember-cli-mirage/response";
import { A } from '@ember/array';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const ESM_TEST_USER = {
	privileges: ['service_catalog'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
	dateFormat: 1,
	timeFormat: '12h'
};

module('Integration | Component | /module-tickets/details/conversation-cards/document/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function (assert) {
		this.store =  this.owner.lookup('service:store');
		this.intl = this.owner.lookup('service:intl');
		this.server.loadFixtures('tickets');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		this.onConversationDelete = () => {
			assert.ok(true, 'On convo delete is called');
		};

		this.onConversationCreate = () => {
			assert.ok(true, 'On convo create is called');
		}

		this.server.get('/api/_/conversations/:id', (schema, request) => {
			let conversation = schema.db.conversations.find(+request.params.id);
			return new Response(200 , {}, {
				conversation
			})
		});

		this.server.delete('/api/_/requested_documents/:id', () => {
			if(this.server.internalServerError) {
				return new Response(500 , {}, {});
			}
			return new Response(204 , {}, {});
		});

		this.server.create('conversation', {
			id: 12,
			user: {
				id: 1,
				name: 'User',
				avatar_url: ''
			}
		});
		this.attachment = this.store.createRecord('attachment', {
			id: 12,
			lastModifiedAt: 'Wed Oct 18 2023 17:37:06 GMT+0530',
			attachmentUrl: 'https://share-esignvqa2.attachments.freshgenie.com/data/helpdesk/attachments/staging/6613/original/E-Sign%20Template_October_2023.pdf?response-content-type=application/pdf&Expires=1697718481&Signature=o8Vmnl1g13pkJSMnCIC9yivH6zsbTZY78EIONT5xNKErMjdGSnmnUrzsgMvORM-fE~OR1w5mDgKuED9byU8r-RC14gZfmbbozoTZ4Rxo9Q70IPkP5Vnsb8wRZQnJVUVsdRBqK5VVWkd6V1bw9l3sGQ6NVxlH0pWLulyxRW8UJtJODelQp44VFkIrcnopNwyouOU7~PIsUo2QrPj~rj-gVNeuKApVKQdkKZBStjB58nJNXQfPPPMCBjJtFXo6T3sp36kPcruhU0n19hfY0xaxyMQ5qalPkX2VZe3Y~DmHgo5~NpRyfjbYDthPVG3WJfHAY9Dv16NyNnasjTtkz6fhDQ__&Key-Pair-Id=K1A1YPEKN10RSV',
			contentType: 'application/pdf',
			name: 'E-Sign Template_October_2023.pdf',
			requestedItemName: 'Requested Item 1',
			active: true,
			hasAccess: true
		});

		this.requestedDocument = this.store.createRecord('requested-document', {
			id: 1,
			name: "E-Sign Template_October_2023.pdf",
			active: true,
			requestedItemName: "Requested Item 1",
			isRestricted: false,
			lastModifiedAt: "2026-01-22T15:15:36+05:30",
			attachment: this.attachment,
			deleted: false
		});

		this.setupData = async ({expired = false, hasAccess = true}) => {
			this.conversation =  await run(() => this.store.findRecord('conversation', 12));
			setProperties(this.attachment, {'active': !expired, 'hasAccess': hasAccess});
			this.conversation.set('attachments', A([this.attachment]));
			this.conversation.set('requestedDocument', this.requestedDocument);
			this.ticketModel =  await run(() => this.store.findRecord('ticket', 13));
			this.showConvoAction = false;
			this.sourceLocation = 'ticketDetailsConversationList';
			const onClickAttachment = sinon.spy();
			this.set('onClickAttachment', onClickAttachment);
			this.set('onAfterAttachmentDeleted', sinon.spy());

			return render(hbs`
				<ModuleTickets::Details::ConversationCards::Document
					@conversation         = {{this.conversation}}
					@ticketModel          = {{this.ticketModel}}
					@showConvoAction      = {{this.showConvoAction}}
					@sourceLocation       = {{this.sourceLocation}}
					@onConversationDelete = {{this.onConversationDelete}}
					@onConversationCreate = {{this.onConversationCreate}}
					@updateView           = {{13}}
					@onClickAttachment	  = {{this.onClickAttachment}}
					@afterAttachmentDeleted = {{this.onAfterAttachmentDeleted}}
				/>
			`);
		}
  });

	hooks.afterEach(async function() {
		this.store.unloadAll('conversation');
		this.store.unloadAll('ticket');
		this.store.unloadAll('attachment');
	});

	test('Render the conversation card for the document - Active document', async function(assert) {
		await this.setupData({});

		assert.dom('[data-test-id="conversation-attachment-container"]').exists('Attachment section is shown part of the convesation card');
		assert.dom('[class="section-title"]').hasText(`${this.intl.t('fs.tickets.conversations.requested_document')} - (Requested Item 1)`);
		assert.dom('[data-test-id="generated-doc"] svg').hasClass('pdf-icon', 'Pdf icon is displayed');
		assert.dom('[data-test-id="file-name"]').hasText('E-Sign Template_October_2023.pdf');
		// assert.dom('[data-test-id="last-modified"]').hasText(this.intl.t('fs.tickets.conversations.last_updated', { date: 'Wed, 18 Oct 2023 5:37 PM' }));
		assert.dom('[data-test-id="attachment-link"]').hasAttribute('href', this.attachment.attachmentUrl);
		await triggerEvent('[data-test-id="attachment-link"]', 'mouseenter');
		await tick(200);
		let tooltip = document.querySelector('.tippy-content');
		assert.dom(tooltip).exists('Tooltip is visible');

	});

	test('Render the conversation card for the document with Nomenclature name - Active document', async function(assert) {
		this.attachment = this.store.createRecord('attachment', {
			id: 13,
			lastModifiedAt: 'Wed Oct 18 2023 17:37:06 GMT+0530',
			attachmentUrl: 'https://share-esignvqa2.attachments.freshgenie.com/data/helpdesk/attachments/staging/6613/original/E-Sign%20Template_October_2023.pdf?response-content-type=application/pdf&Expires=1697718481&Signature=o8Vmnl1g13pkJSMnCIC9yivH6zsbTZY78EIONT5xNKErMjdGSnmnUrzsgMvORM-fE~OR1w5mDgKuED9byU8r-RC14gZfmbbozoTZ4Rxo9Q70IPkP5Vnsb8wRZQnJVUVsdRBqK5VVWkd6V1bw9l3sGQ6NVxlH0pWLulyxRW8UJtJODelQp44VFkIrcnopNwyouOU7~PIsUo2QrPj~rj-gVNeuKApVKQdkKZBStjB58nJNXQfPPPMCBjJtFXo6T3sp36kPcruhU0n19hfY0xaxyMQ5qalPkX2VZe3Y~DmHgo5~NpRyfjbYDthPVG3WJfHAY9Dv16NyNnasjTtkz6fhDQ__&Key-Pair-Id=K1A1YPEKN10RSV',
			contentType: 'application/pdf',
			name: 'Esign_asdkfjlqwertyuiopasdfghjklmnbvcxzpoiuytrewqasdfghjklmnbvcxzqwertyuiopasdfghjklmnbvcxzqwertyuioyuiopasdfghjklmnbvcxzqwertyuio_V1.pdf',
			requestedItemName: 'Requested Item 1',
			active: true,
			hasAccess: true
		});
		await this.setupData({});
		assert.dom('[data-test-id="file-name"] .ellipsis').hasText('Esign_asdkfjlqwertyuiopasdfghjklmnbvcxzpoiuytrewqasdfghjklmnbvcxzqwertyuiopasdfghjklmnbvcxzqwertyuioyuiopasdfghjklmnbvcxzqwertyuio_', 'File name is truncated');
		assert.dom('[data-test-id="file-name"] > span:last-of-type').hasText('V1.pdf', 'Version and extension are shown');
	});

	test('Render the conversation card for the document with Nomenclature name for existing document - Active document', async function(assert) {
		this.attachment = this.store.createRecord('attachment', {
			id: 13,
			lastModifiedAt: 'Wed Oct 18 2023 17:37:06 GMT+0530',
			attachmentUrl: 'https://share-esignvqa2.attachments.freshgenie.com/data/helpdesk/attachments/staging/6613/original/E-Sign%20Template_October_2023.pdf?response-content-type=application/pdf&Expires=1697718481&Signature=o8Vmnl1g13pkJSMnCIC9yivH6zsbTZY78EIONT5xNKErMjdGSnmnUrzsgMvORM-fE~OR1w5mDgKuED9byU8r-RC14gZfmbbozoTZ4Rxo9Q70IPkP5Vnsb8wRZQnJVUVsdRBqK5VVWkd6V1bw9l3sGQ6NVxlH0pWLulyxRW8UJtJODelQp44VFkIrcnopNwyouOU7~PIsUo2QrPj~rj-gVNeuKApVKQdkKZBStjB58nJNXQfPPPMCBjJtFXo6T3sp36kPcruhU0n19hfY0xaxyMQ5qalPkX2VZe3Y~DmHgo5~NpRyfjbYDthPVG3WJfHAY9Dv16NyNnasjTtkz6fhDQ__&Key-Pair-Id=K1A1YPEKN10RSV',
			contentType: 'application/pdf',
			name: 'Esign_asdkfjlqwertyuiopasdfghjklmnbvcxzpoiuytrewqasdfghjklmnbvcxzqwertyuiopasdfghjklmnbvcxzqwertyuioyuiopasdfghjklmnbvcxzqwertyuio.pdf',
			requestedItemName: 'Requested Item 1',
			active: true,
			hasAccess: true
		});
		await this.setupData({});
		assert.dom('[data-test-id="file-name"]').hasText('Esign_asdkfjlqwertyuiopasdfghjklmnbvcxzpoiuytrewqasdfghjklmnbvcxzqwertyuiopasdfghjklmnbvcxzqwertyuioyuiopasdfghjklmnbvcxzqwertyuio.pdf');
	});

	test('Render the conversation card for the document - Expired document', async function(assert) {
			await this.setupData({expired: true});

			assert.dom('[data-test-id="generated-doc"] svg').hasClass('invalid-file', 'Invalid icon is displayed for expired document');
			assert.dom('[data-test-id="expired-note"] [data-test-id="expired-note-icon"]').exists('Info icon is shown');
			assert.dom('[data-test-id="expired-note"]').hasText(this.intl.t('fs.tickets.conversations.document_expired'));
	});

	test('Render the conversation card for the document - No access to document', async function(assert) {
		stubCurrentAccount({
			...ESM_TEST_USER,
			hasOrIsOldSandboxAccount: false,
		});
		await this.setupData({expired: false, hasAccess: false});

		assert.dom('[data-test-id="no-access-info"]').exists('No access info container is shown');
		assert.dom('[data-test-id="no-access-info"]').hasText(this.intl.t('fs.module_admin.document_templates.document_no_view_access'), 'No access to this document');
	});

	test('call onClickAttachment action on click of attachment link', async function(assert) {
		await this.setupData({});
		await triggerEvent('[data-test-id="generated-doc"] [data-test-id="file-name"]', 'click');
		assert.ok(this.onClickAttachment.calledOnce, 'On click attachment action is called');
		assert.ok(this.onClickAttachment.calledWith(this.attachment), 'On click attachment action is called with correct params');
	});

	test('should delete the requested document when delete button is clicked', async function(assert) {
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			temp_features: ['esm_doc_list_view']
		});
		stubCurrentUser({
			...ESM_TEST_USER,
			privileges: ['delete_requested_document'],
			scoped_privileges: { 0: ['delete_requested_document'], 1: [], 2: [], 3: []}
		});
		let successToastrSpy = spyFlashMessage("success");
		await this.setupData({});
		await triggerEvent('[data-test-id="requested-document-delete-btn"]', 'click');
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.form.attachfile.delete_success_message')), 'Success toast is called');
	});

	test('should show error toaster if the delete document request fails', async function(assert) {
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			temp_features: ['esm_doc_list_view']
		});
		stubCurrentUser({
			...ESM_TEST_USER,
			privileges: ['delete_requested_document'],
			scoped_privileges: { 0: ['delete_requested_document'], 1: [], 2: [], 3: []}
		});
		this.server.internalServerError = true;
		let errorToastrSpy = spyFlashMessage("danger");
		await this.setupData({});
		await triggerEvent('[data-test-id="requested-document-delete-btn"]', 'click');
		assert.ok(errorToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Error toast is called');
	});

	test('should not show delete button if the user does not have delete_requested_document privilege', async function(assert) {
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			temp_features: ['esm_doc_list_view']
		});
		await this.setupData({});
		assert.dom('[data-test-id="requested-document-delete-btn"]').doesNotExist('Delete button is not shown');
	});
});
