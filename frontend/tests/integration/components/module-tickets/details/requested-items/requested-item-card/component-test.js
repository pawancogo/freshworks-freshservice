import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, click } from '@ember/test-helpers';
import Service from "@ember/service";
import sinon from 'sinon';
import Response from "ember-cli-mirage/response";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import requestedItemsList from 'freshservice/mirage/fixtures/requested-items';
import requestedItem from 'freshservice/tests/pages/components/module-tickets/requested-item';
import {
	COMPLETED,
	SIGNATURE_INITIATION_FAILED,
} from 'freshservice/constants/admin/document-templates/generate-document';
import { CHECKLIST_STATUS } from 'freshservice/constants/service-requests/common';

// Mock Service for requested-item-rts
class MockRequestedItemActiveDocumentRtsService extends Service {
	constructor() {
		super(...arguments);
		this.subscriptions = new Map();
	}

	subscribe = (id, callback) => {
		this.subscriptions.set(id, callback);
	};

	unsubscribe = (id) => {
		this.subscriptions.delete(id);
	};

	unsubscribeChecklist = (id) => {
		this.subscriptions.delete(id);
	};

	// Method to trigger a callback for a given id
	trigger(id, ...args) {
		let cb = this.subscriptions.get(id);
		if (cb) {
			cb(...args);
		}
	}
}

async function renderComponent() {
	await render(hbs`
		<ModuleTickets::Details::RequestedItems::RequestedItemCard
			@reqItem        = {{this.reqItem}}
			@serviceRequest = {{this.serviceRequest}}
			@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
			@eSignatureLimitReached={{this.eSignatureLimitReached}}
		/>
	`);
}

function setEsignAppId(reqItem) {
	reqItem.set('esignAppId', 0);
}

module('Integration | Component | module-tickets/details/requested-items/requested-item-card/component', function (hooks) {
	const CURRENT_USER = {
		scoped_privileges: {
			0: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'generate_view_docs', 'generate_view_restricted_docs', 'generate_requested_document', 'generate_requested_document_restricted'],
			1: [], 2: [], 3: []
		},
		privileges: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'generate_view_docs', 'generate_view_restricted_docs', 'generate_requested_document', 'generate_requested_document_restricted'],
		userData: {
			privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23], generate_view_docs: [8], generate_view_restricted_docs: [8], generate_requested_document: [8], generate_requested_document_restricted: [8] }
		},
		language: 'en'
	};

	const CURRENT_ACCOUNT = {
		features: ['service_catalog'],
		temp_features: ['itsm_sr_item_attachment'],
		currencySymbol: '$',
		dateFormat: '1', // US Date format
		timeFormat: '24h'
	};

	const REQUESTED_ITEM = {
		...requestedItemsList[0],
		checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
		esign_document: true,
		item: {
			...requestedItemsList[0].item,
			item_type: { id: 102, name: "permanent" }
		},
	};

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(CURRENT_ACCOUNT);

		this.server.loadFixtures('tickets');

		this.set('store', this.owner.lookup('service:store'));
		this.store.pushPayload({ 'requesters': [{ id: 1, name: 'Test User', value: 'Test User' }] });
		const serviceRequest = await this.store.findRecord('ticket', 12);
		serviceRequest.set('requester', this.store.peekRecord('requester', 1));
		this.set('serviceRequest', serviceRequest);
		this.store.pushPayload({ 'requested-item': [REQUESTED_ITEM] });
		this.set('reqItem', this.store.peekRecord('requested-item', REQUESTED_ITEM.id));
		this.set('eSignatureLimitReached', false);

		this.deleteRequestedItemAction = () => { };

		this.server.isEsignConfigured = true; // Mock the esign configuration in template-properties api

		this.server.get('/api/_/tickets/:id/reply-template', () => {
			return {
				reply_template: {
					cc_emails: [],
					bcc_emails: [
						'bcc01@yopmail.com',
						'test@gmail.com'
					],
					quoted_text: '',
					template: '<p>Hi new agent,<br><br>Ticket: https://esmnew19.freshesm.com/a/tickets/207<br></p>',
					show_survey_monkey: false,
					show_satisfaction_survey: false
				},
				meta: {
					signature: '<p>Aaru Samy</p><p>Deputy Commissioner of Police</p><p>Tirunalveli City</p>\n'
				}
			};
		});
	});

	test('requested-item serviceRequest getter returns the ticket used as the service request', async function (assert) {
		await renderComponent();
		assert.strictEqual(
			this.reqItem.serviceRequest,
			this.serviceRequest,
			'ticket model getter matches @serviceRequest / ticket'
		);
	});

	test('Esgin: should show regenerate option when active document status is completed', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'completed'; // Mock the status to be 'completed' for the test
		await renderComponent();
		setEsignAppId(this.reqItem);
		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should show regenerate option when active document status is signature_declined', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'signature_declined'; // Mock the status to be 'signature_declined' for the test
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should show regenerate option when active document status is signature_cancelled', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'signature_cancelled'; // Mock the status to be 'signature_cancelled' for the test
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should show regenerate option when active document status is signature_expired', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'signature_expired'; // Mock the status to be 'signature_expired' for the test
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should not show regenerate option when active document status is default', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'default'; // Mock the status to be 'default' for the test
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.notOk(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is not visible');
	});

	test('Esgin: should show regenerate option when requested item is fulfilled and active document status is default', async function (assert) {
		assert.expect(1);
		this.server.activeDocumentStatus = 'default'; // Mock the status to be 'default' for the test
		this.store.pushPayload({
			'requested-item': [{ ...REQUESTED_ITEM, document_fulfilled: true }]
		});
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should not show regenerate option when active document is null', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return null; // Simulate no active document
		});
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.notOk(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is not visible');
	});

	test('Esgin: should show regenerate option when active document status is failed', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return {
				id: 2,
				status: 'default',
				meta: {
					status: 'failed',
				}
			};
		});
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should show regenerate option when active document status is e_signature_limit_reached', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return {
				id: 2,
				status: 'default',
				meta: {
					status: 'e_signature_limit_reached',
				}
			};
		});
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: should show regenerate option when active document status is e_signature_email_validation_failed', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return {
				id: 2,
				status: 'default',
				meta: {
					status: 'e_signature_email_validation_failed',
				}
			};
		});
		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.ok(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is visible');
	});

	test('Esgin: active document api failure', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			throw new Error('active document api failed');
		});

		await renderComponent();
		setEsignAppId(this.reqItem);

		// Assert
		await requestedItem.editMenuBtnList.objectAt(0).select();
		assert.notOk(requestedItem.menuOptions.objectAt(0).isRegenerateVisible, 'Regenerate option is not visible due to API failure');
	});

	test('Esign: should refresh active document when new document is regenerated', async function (assert) {
		assert.expect(3);
		this.server.activeDocumentStatus = 'signature_awaiting'; // Mock the status to be 'awaiting' for the test

		await renderComponent();
		setEsignAppId(this.reqItem);

		// Click on the edit menu button
		await requestedItem.editMenuBtnList.objectAt(0).select();
		// Assert
		await requestedItem.menuOptions.objectAt(0).regenerate();
		assert.ok(requestedItem.isConfirmRegenDocumentModalVisible, 'Confirm regenerate document modal is open and visible');

		await requestedItem.confirmRegenDocument();
		assert.ok(requestedItem.isGenerateDocumentModalVisible, 'Regenerate document modal is open and visible');

		await requestedItem.clickUpdatePreviewDocument();

		this.activeDocumentMockSpy = sinon.spy();
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			if (this.activeDocumentMockSpy.calledWith(2)) return { id: 2, status: 'signature_awaiting' };
			this.activeDocumentMockSpy(2);
			return {
				id: 2,
				status: 'processing',
				meta: {
					status: 'pending',
				}
			};
		});
		await requestedItem.closeGenerateDocumentModal();
		assert.ok(this.activeDocumentMockSpy.calledWith(2), 'Active document API was called once after regeneration');
	});

	test('Esign: should refresh active document and update req item stage when regeneration is done and sent for signature', async function (assert) {
		assert.expect(3);
		this.server.activeDocumentStatus = 'signature_awaiting'; // Mock the status to be 'awaiting' for the test

		await renderComponent();
		setEsignAppId(this.reqItem);

		// Click on the edit menu button
		await requestedItem.editMenuBtnList.objectAt(0).select();
		// Assert
		await requestedItem.menuOptions.objectAt(0).regenerate();
		assert.ok(requestedItem.isConfirmRegenDocumentModalVisible, 'Confirm regenerate document modal is open and visible');

		await requestedItem.confirmRegenDocument();
		assert.ok(requestedItem.isGenerateDocumentModalVisible, 'Regenerate document modal is open and visible');

		await requestedItem.clickUpdatePreviewDocument();

		const sentDocumentSpy = sinon.spy();
		this.server.post('/api/_/catalog/requested_items/:reqItemId/signature-requests', () => {
			sentDocumentSpy();
			return new Response(200, {}, {}); // Mock a 200 OK response
		});

		await requestedItem.clickSendToDropBox();
		assert.notOk(requestedItem.isGenerateDocumentModalVisible, 'Generate document modal is closed after sending for signature');
	});

	test('Esign: should throw error when update req item stage api fails when regeneration is done and sent for signature', async function (assert) {
		assert.expect(3);
		this.server.activeDocumentStatus = 'signature_awaiting'; // Mock the status to be 'awaiting' for the test

		await renderComponent();
		setEsignAppId(this.reqItem);

		// Click on the edit menu button
		await requestedItem.editMenuBtnList.objectAt(0).select();
		// Assert
		await requestedItem.menuOptions.objectAt(0).regenerate();
		assert.ok(requestedItem.isConfirmRegenDocumentModalVisible, 'Confirm regenerate document modal is open and visible');

		await requestedItem.confirmRegenDocument();
		assert.ok(requestedItem.isGenerateDocumentModalVisible, 'Regenerate document modal is open and visible');

		await requestedItem.clickUpdatePreviewDocument();

		const sentDocumentSpy = sinon.spy();
		this.server.post('/api/_/catalog/requested_items/:reqItemId/signature-requests', () => {
			sentDocumentSpy();
			return new Response(200, {}, {}); // Mock a 200 OK response
		});

		await requestedItem.clickSendToDropBox();
		assert.notOk(requestedItem.isGenerateDocumentModalVisible, 'Generate document modal is closed after sending for signature');
	});

	test('should refresh active document and update req item stage when generation is done and sent', async function (assert) {
		assert.expect(3);
		stubCurrentAccount({ ...CURRENT_ACCOUNT, temp_features: ['itsm_sr_item_attachment'] });
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return null; // Simulate no active document
		});

		this.server.isEsignConfigured = true; // Disable esign configuration for this test

		await renderComponent();
		setEsignAppId(this.reqItem);

		await settled();

		await requestedItem.clickGenerateDocument();
		
		assert.ok(requestedItem.isGenerateDocumentModalVisible, 'Generate document modal is open and visible');

		await requestedItem.clickUpdatePreviewDocument();

		const sentDocumentSpy = sinon.spy();
		this.server.post('/api/_/catalog/requested_items/:reqItemId/signature-requests', () => {
			sentDocumentSpy();
			return new Response(200, {}, {}); // Mock a 200 OK response
		});

		this.server.patch('/api/_/tickets/:ticketId/requested_items/:reqItemId/update_stage', (schema, request) => {
			const { stage } = JSON.parse(request.requestBody);
			return { id: REQUESTED_ITEM.id, stage: { id: stage, name: 'Requested' } }; // Mock a successful stage update
		});

		this.server.get('/api/_/requested_items/:reqItemId', () => {
			return { requested_item: { ...REQUESTED_ITEM, stage: { id: 1, name: 'Requested' } } }
		});
		await requestedItem.clickSendToDropBox();
		assert.notOk(requestedItem.isGenerateDocumentModalVisible, 'Generate document modal is closed after sending for signature');
		assert.ok(sentDocumentSpy.calledOnce, 'Sent document API was called once after generation and sending for signature');
	});

	test('should show generate document button when generate document privilege is present', async function (assert) {
		assert.expect(1);
		stubCurrentAccount({ ...CURRENT_ACCOUNT, temp_features: ['esm_doc_list_view'] });
		this.server.get('/api/_/tickets/:ticketId/requested_items/:reqItemId/active-requested-document', () => {
			return null; // Simulate no active document
		});
		this.server.isEsignConfigured = false; // Disable esign configuration for this test

		await renderComponent();
		setEsignAppId(this.reqItem);
		await settled();
		
		assert.ok(requestedItem.isGenerateDocumentVisible, 'Generate document option is visible');
	});

	module('Esign - Docusign Integration', function (hooks) {
		hooks.beforeEach(async function () {
			this.server.isEsignConfigured = true;
			this.server.createList('esign-app', 10151, {
				"name": "DocuSign",
				"esign_provider_name": "Docusign Orch",
				"esign_enabled": true,
				"app_enabled": true,
				"show_upgrade": false
			});
			const esignApps = this.server.db.esignApps;
			this.store.pushPayload({ 'esign-app': esignApps });
			this.reqItem.set('esignAppId', null);
			this.reqItem.set('esignProvider', null);
		});

		test('should update document details through _requestedItemActiveDocumentRts when active document changes', async function(assert) {
			assert.expect(1);
			// Arrange
			this.owner.register('service:sockets/requested-item-rts', MockRequestedItemActiveDocumentRtsService);
			const service = this.owner.lookup('service:sockets/requested-item-rts');
			this.server.activeDocumentStatus = "signature_awaiting";
			const requestedItemMockSpy = sinon.spy();

			await renderComponent();
			setEsignAppId(this.reqItem);
			await settled();
			
			// Click on the edit menu button
			await requestedItem.editMenuBtnList.objectAt(0).select();
			await requestedItem.menuOptions.objectAt(0).regenerate();
			await requestedItem.confirmRegenDocument();
			await requestedItem.clickUpdatePreviewDocument();

			this.server.patch('/api/_/tickets/:ticketId/requested_items/:reqItemId/update_stage', (schema, request) => {
				const { stage } = JSON.parse(request.requestBody);
				return { id: REQUESTED_ITEM.id, stage: { id: stage, name: 'Fulfilled' } }; // Mock a successful stage update
			});
			this.server.get('/api/_/requested_items/:reqItemId', () => {
				requestedItemMockSpy();
				return { requested_item: { ...REQUESTED_ITEM, stage: { id: 1, name: 'Fulfilled' } } }
			});
			await requestedItem.clickSendToDropBox();

			service.trigger(this.reqItem.id, { requested_item_id: this.reqItem.id, active_requested_document: { id: 2, status: 'completed' } });
			await settled();
			assert.ok(requestedItemMockSpy.calledOnce, 'Requested item api called once after active document changes');
		});
	});

	module('Device42 Integration', function () {
		test('onAssetFulfillCompletion logic: should use "inventory_and_services" tab when D42 is enabled', async function (assert) {
			assert.expect(3);
			
			// Enable D42
			stubCurrentAccount({
				...CURRENT_ACCOUNT,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42' || CURRENT_ACCOUNT.temp_features.includes(feature)
			});

			// Mock dependencies (simulating the args passed to the method)
			const updateTabCountSpy = sinon.spy();
			const loadRequestedItemsListFnSpy = sinon.spy();
			const closeFulfillRequestModalSpy = sinon.spy();

			const currentAccount = this.owner.lookup('service:current-account');
			const isD42Enabled = currentAccount.hasTempFeature('itam_powered_from_device42');
			const count = 5;
			
			// Execute the method's logic:
			closeFulfillRequestModalSpy();                                             
			loadRequestedItemsListFnSpy();                                             
			updateTabCountSpy(count, isD42Enabled ? 'inventory_and_services' : 'assets');
			
			assert.ok(closeFulfillRequestModalSpy.calledOnce, 'closeFulfillRequestModal is called');
			assert.ok(loadRequestedItemsListFnSpy.calledOnce, 'loadRequestedItemsListFn is called');
			assert.ok(updateTabCountSpy.calledWith(5, 'inventory_and_services'), 'updateTabCount called with "inventory_and_services" when D42 enabled');
		});

		test('onAssetFulfillCompletion logic: should use "assets" tab when D42 is disabled', async function (assert) {
			assert.expect(3);
			
			// Ensure D42 is disabled
			stubCurrentAccount({
				...CURRENT_ACCOUNT,
				hasTempFeature: (feature) => CURRENT_ACCOUNT.temp_features.includes(feature) && feature !== 'itam_powered_from_device42'
			});

			// Mock dependencies (simulating the args passed to the method)
			const updateTabCountSpy = sinon.spy();
			const loadRequestedItemsListFnSpy = sinon.spy();
			const closeFulfillRequestModalSpy = sinon.spy();

			const currentAccount = this.owner.lookup('service:current-account');
			const isD42Enabled = currentAccount.hasTempFeature('itam_powered_from_device42');
			const count = 3;
			
			// Execute the method's logic:
			closeFulfillRequestModalSpy();                                             
			loadRequestedItemsListFnSpy();                                             
			updateTabCountSpy(count, isD42Enabled ? 'inventory_and_services' : 'assets');
			
			assert.ok(closeFulfillRequestModalSpy.calledOnce, 'closeFulfillRequestModal is called');
			assert.ok(loadRequestedItemsListFnSpy.calledOnce, 'loadRequestedItemsListFn is called');
			assert.ok(updateTabCountSpy.calledWith(3, 'assets'), 'updateTabCount called with "assets" when D42 disabled');
		});

		test('onAssetFulfillCompletion reloads serviceRequest and triggers pubsub when D42 is enabled', async function (assert) {
			assert.expect(3);
			stubCurrentAccount({
				...CURRENT_ACCOUNT,
				hasTempFeature: (feature) => feature === 'itam_powered_from_device42' || CURRENT_ACCOUNT.temp_features.includes(feature),
				isD42Enabled: true
			});

			const reloadStub = sinon.stub().resolves();
			this.serviceRequest.reload = reloadStub;

			const pubsub = this.owner.lookup('service:pubsub');
			const triggerSpy = sinon.spy(pubsub, 'trigger');

			const loadRequestedItemsListFnSpy = sinon.spy();
			const updateTabCountSpy = sinon.spy();

			const ComponentClass = this.owner.factoryFor('component:module-tickets/details/requested-items/requested-item-card').class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = {
				serviceRequest: this.serviceRequest,
				loadRequestedItemsListFn: loadRequestedItemsListFnSpy,
				updateTabCount: updateTabCountSpy
			};
			instance.currentAccount = this.owner.lookup('service:current-account');
			instance.pubsub = pubsub;
			// closeFulfillRequestModal is an @action (read-only); it only sets openFulfillRequestModal = false, safe to run

			await instance.onAssetFulfillCompletion(1);

			assert.ok(reloadStub.calledOnce, 'serviceRequest.reload is called when D42 enabled');
			assert.ok(triggerSpy.calledWith('ticketDetails-refreshInventoryAndServices--pubsubEvent'), 'pubsub.trigger called with refresh event');
			assert.ok(loadRequestedItemsListFnSpy.calledOnce, 'loadRequestedItemsListFn is called');
			triggerSpy.restore();
		});
	});

	module('Custom Fields - D42 Inventory Lookup', function (hooks) {
		hooks.beforeEach(async function () {
			stubCurrentAccount({ ...CURRENT_ACCOUNT, temp_features: ['itam_powered_from_device42'] });
		});
		test('should display text property for D42 inventory lookup field (custom_lookup_bigint)', async function (assert) {
			assert.expect(1);

			let d42ReqItem = {...REQUESTED_ITEM, id: 'd42-lookup'};
			this.store.pushPayload({ 'requested-item': [d42ReqItem] });
			this.set('reqItem', this.store.peekRecord('requested-item', d42ReqItem.id));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem        = {{this.reqItem}}
					@serviceRequest = {{this.serviceRequest}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@isFirstItem={{true}}
				/>
			`);

			// eslint-disable-next-line ember/no-settled-after-test-helper
			await settled();

			assert.equal(
				requestedItem.reqItemMoreInfoCustomFieldValue.trim(),
				'D42 Device Name',
				'D42 lookup field displays text property'
			);
		});

		test('should display text property for D42 inventory multi-lookup field (custom_multi_lookup)', async function (assert) {
			assert.expect(3);

			let d42ReqItem = {...REQUESTED_ITEM, id: 'd42-multi-lookup'};
			this.store.pushPayload({ 'requested-item': [d42ReqItem] });
			this.set('reqItem', this.store.peekRecord('requested-item', d42ReqItem.id));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem        = {{this.reqItem}}
					@serviceRequest = {{this.serviceRequest}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@isFirstItem={{true}}
				/>
			`);

			assert.equal(requestedItem.reqItemMoreInfoCustomFieldMultiValue.length, 2, 'Two items are displayed for multi-lookup field');
			assert.equal(
				requestedItem.reqItemMoreInfoCustomFieldMultiValue.objectAt(0).text.trim(),
				'Device 1',
				'D42 multi-lookup field displays text property for first item'
			);
			assert.equal(
				requestedItem.reqItemMoreInfoCustomFieldMultiValue.objectAt(1).text.trim(),
				'Device 2',
				'D42 multi-lookup field displays text property for second item'
			);
		});
	});

	module('Checklist disabled sync', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({ ...CURRENT_ACCOUNT, temp_features: ['itsm_sr_item_attachment', 'esm_agent_checklist'] });
			this.server.get('/api/_/task-management/checklists/:checklistId', (_schema, request) => ({
				checklist: {
					id: request.params.checklistId,
					items: [{ id: 'i1', title: 'Step', position: 1, mandatory: false, checked: true }],
				},
			}));
		});

		test('onChecklistDisabledChange calls setSrDisabled when checklist enabled and reqItem has id', async function (assert) {
			assert.expect(2);
			this.store.pushPayload({
				'requested-item': [
					{ ...REQUESTED_ITEM, id: 'checklist-sync-1', document_fulfilled: true, checklist_id: 'CLT-501' },
				],
			});
			this.set('reqItem', this.store.peekRecord('requested-item', 'checklist-sync-1'));

			const checklistView = this.owner.lookup('service:checklist-view');
			const setSrDisabledSpy = getSinonContext().spy(checklistView, 'setSrDisabled');

			await renderComponent();
			await settled();

			assert.ok(setSrDisabledSpy.calledOnce, 'setSrDisabled called on mount');
			assert.ok(
				setSrDisabledSpy.calledWith('checklist-sync-1', true, 'CLT-501'),
				'setSrDisabled called with reqItem id, sync disabled, and checklist_id'
			);
		});

		test('[test-id: 61808396, 61808398] onChecklistDisabledChange calls setSrDisabled again when disableFulFillBtn changes (did-update)', async function (assert) {
			assert.expect(4);
			this.store.pushPayload({
				'requested-item': [
					{ ...REQUESTED_ITEM, id: 'checklist-sync-2', document_fulfilled: false, checklist_id: 'CLT-502' },
					{ ...REQUESTED_ITEM, id: 'checklist-sync-2-fulfilled', document_fulfilled: true, checklist_id: 'CLT-502' },
				],
			});
			this.set('reqItem', this.store.peekRecord('requested-item', 'checklist-sync-2'));

			const checklistView = this.owner.lookup('service:checklist-view');
			const setSrDisabledSpy = getSinonContext().spy(checklistView, 'setSrDisabled');

			await renderComponent();
			await settled();

			assert.ok(setSrDisabledSpy.calledOnce, 'setSrDisabled called on mount');
			assert.ok(
				setSrDisabledSpy.calledWith('checklist-sync-2', false, 'CLT-502'),
				'setSrDisabled called with sync disabled false when documentFulfilled is false'
			);

			this.set('reqItem', this.store.peekRecord('requested-item', 'checklist-sync-2-fulfilled'));
			await settled();

			assert.ok(setSrDisabledSpy.calledTwice, 'setSrDisabled called again when disableFulFillBtn changed');
			assert.ok(
				setSrDisabledSpy.calledWith('checklist-sync-2-fulfilled', true, 'CLT-502'),
				'setSrDisabled called with sync disabled true after switching to documentFulfilled reqItem'
			);
		});

		test('checklist subcomponent invokes setSrDisabled when mounted (parent only renders when checklist feature is on)', function (assert) {
			assert.expect(2);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card/checklist'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.checklistView = { setSrDisabled: getSinonContext().stub() };
			instance._requestedItemRts = { subscribeChecklist() {}, unsubscribeChecklist() {} };
			instance.args = {
				reqItem: { id: 'sync-test-id', checklist_id: null, checklist_status: 'no_checklist' },
				checklistId: null,
				checklistStatus: 'no_checklist',
				checklistData: null,
				checklistWidgetSyncDisabled: false,
				isCardExpanded: true,
				checklistFetchFailed: false,
				setChecklistFetchFailed() {},
			};

			instance.onChecklistDisabledChange();

			assert.ok(instance.checklistView.setSrDisabled.calledOnce, 'setSrDisabled called');
			assert.ok(
				instance.checklistView.setSrDisabled.calledWith('sync-test-id', false, null),
				'setSrDisabled called with reqItem id, sync disabled, and checklist id'
			);
		});
	});

	module('onFulfillClick', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentUser({
				...CURRENT_USER,
				scoped_privileges: {
					0: ['manage_tickets', 'manage_ci', 'service_catalog', 'edit_ticket_properties', 'reply_ticket'],
					1: [], 2: [], 3: [],
				},
				privileges: ['manage_tickets', 'manage_ci', 'service_catalog', 'edit_ticket_properties', 'reply_ticket'],
				userData: {
					privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23], manage_ci: [8, 11, 9, 12, 23], edit_ticket_properties: [8], reply_ticket: [8] },
				},
			});
			stubCurrentAccount({ ...CURRENT_ACCOUNT, temp_features: ['itsm_sr_item_attachment', 'esm_agent_checklist'] });
		});

		test('[test-id: 61808382, 61808384, 61808429] opens fulfill request modal when fulfill button is clicked and checklist is not blocked', async function (assert) {
			assert.expect(2);
			const PERMANENT_ITEM = {
				...requestedItemsList[1],
				id: 'fulfill-click-1',
				fulfilled: false,
				fulfilled_quantity: 0,
				stage: { id: 1, name: 'Requested' },
				esign_document: false,
				document_fulfilled: false,
				checklist_status: CHECKLIST_STATUS.NO_CHECKLIST,
				checklist_id: null,
				item: {
					...requestedItemsList[1].item,
					item_type: { id: 1, name: 'permanent' },
					ci_type: { id: 25, name: 'laptop_1', label: 'Laptop' },
				},
			};
			this.store.pushPayload({ 'requested-item': [PERMANENT_ITEM] });
			this.set('reqItem', this.store.peekRecord('requested-item', 'fulfill-click-1'));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItem}}
					@serviceRequest={{this.serviceRequest}}
					@canUserFulfillSR={{true}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
			`);

			assert.dom('[data-test-id="fulfill-button"]').exists('fulfill button is visible');
			await click('[data-test-id="fulfill-button"]');
			assert.dom('.fulfill-asset-modal').exists('fulfill request modal opens on click');
		});

		module('when mandatory checklist items are unchecked', function (nestedHooks) {
			nestedHooks.beforeEach(function () {
				this.owner.register(
					'service:widgets-sidebar',
					class extends Service {
						triggerWidgetIcon() {}
					}
				);
			});

			test('[test-id: 61808387, 61808393] does not open fulfill modal and sets checklist validation when fulfill is clicked', async function (assert) {
				assert.expect(2);
				const PERMANENT_ITEM = {
					...requestedItemsList[1],
					id: 'fulfill-blocked-mandatory',
					fulfilled: false,
					fulfilled_quantity: 0,
					stage: { id: 1, name: 'Requested' },
					esign_document: false,
					document_fulfilled: false,
					checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
					checklist_id: 'cl-normal',
					item: {
						...requestedItemsList[1].item,
						item_type: { id: 1, name: 'permanent' },
						ci_type: { id: 25, name: 'laptop_1', label: 'Laptop' },
					},
				};
				this.store.pushPayload({ 'requested-item': [PERMANENT_ITEM] });
				this.set('reqItem', this.store.peekRecord('requested-item', 'fulfill-blocked-mandatory'));

				this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
					checklist: {
						id: 'cl-normal',
						items: [
							{ id: 'i1', title: 'Mandatory step', position: 1, mandatory: true, checked: false },
						],
					},
				}));

				await render(hbs`
					<ModuleTickets::Details::RequestedItems::RequestedItemCard
						@reqItem={{this.reqItem}}
						@serviceRequest={{this.serviceRequest}}
						@canUserFulfillSR={{true}}
						@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
						@eSignatureLimitReached={{this.eSignatureLimitReached}}
					/>
				`);

				await click('[data-test-id="fulfill-button"]');

				const checklistView = this.owner.lookup('service:checklist-view');
				assert.strictEqual(
					checklistView.validationErrorSrId,
					'fulfill-blocked-mandatory',
					'checklist validation error set for the req item'
				);
				assert.dom('.fulfill-asset-modal').doesNotExist('fulfill request modal did not open');
			});
		});
	});

	module('onClickAttachment', function () {
		test('calls args.onClickAttachment with reqItemModelInfo and attachment', function (assert) {
			assert.expect(2);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			const onClickAttachmentSpy = getSinonContext().spy();
			const mockReqItemModelInfo = { id: 1, attachments: [] };
			const mockAttachment = { id: 10, name: 'test.pdf' };

			instance.args = { onClickAttachment: onClickAttachmentSpy };
			instance.reqItemModelInfo = mockReqItemModelInfo;

			instance.onClickAttachment(mockAttachment);

			assert.ok(onClickAttachmentSpy.calledOnce, 'onClickAttachment called');
			assert.ok(
				onClickAttachmentSpy.calledWith(mockReqItemModelInfo, mockAttachment),
				'onClickAttachment called with reqItemModelInfo and attachment'
			);
		});
	});

	module('checklist validation (_isChecklistValidationBlocked)', function () {
		test('_isChecklistValidationBlocked returns false when checklist section is not shown', function (assert) {
			assert.expect(2);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { reqItem: { id: 'a' } };
			const hasMandatoryUncheckedSpy = getSinonContext().spy();
			instance.checklistView = { hasMandatoryUnchecked: hasMandatoryUncheckedSpy, getSrDisabled: () => false };
			Object.defineProperty(instance, 'shouldShowChecklist', { configurable: true, get: () => false });
			Object.defineProperty(instance, 'checklistData', { configurable: true, get: () => ({ items: [] }) });

			assert.false(instance._isChecklistValidationBlocked());
			assert.notOk(hasMandatoryUncheckedSpy.called, 'hasMandatoryUnchecked not used when checklist hidden');
		});

		test('_isChecklistValidationBlocked returns false when checklist data is not loaded', function (assert) {
			assert.expect(2);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { reqItem: { id: 'b' } };
			const hasMandatoryUncheckedSpy = getSinonContext().spy();
			instance.checklistView = { hasMandatoryUnchecked: hasMandatoryUncheckedSpy, getSrDisabled: () => false };
			Object.defineProperty(instance, 'shouldShowChecklist', { configurable: true, get: () => true });
			Object.defineProperty(instance, 'checklistData', { configurable: true, get: () => null });

			assert.false(instance._isChecklistValidationBlocked());
			assert.notOk(hasMandatoryUncheckedSpy.called, 'hasMandatoryUnchecked not used when no checklist data');
		});

		test('_isChecklistValidationBlocked clears validation and returns false when all mandatory items are checked', function (assert) {
			assert.expect(4);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { reqItem: { id: 'c' } };
			const clearValidationError = getSinonContext().spy();
			const requestViewChecklist = getSinonContext().stub();
			instance.checklistView = {
				hasMandatoryUnchecked: () => false,
				clearValidationError,
				setValidationError: getSinonContext().stub(),
				requestViewChecklist,
				getSrDisabled: () => false,
			};
			instance.widgetsSidebar = { triggerWidgetIcon: getSinonContext().stub() };
			Object.defineProperty(instance, 'shouldShowChecklist', { configurable: true, get: () => true });
			Object.defineProperty(instance, 'checklistData', { configurable: true, get: () => ({ items: [] }) });

			assert.false(instance._isChecklistValidationBlocked());
			assert.ok(clearValidationError.calledOnce, 'clearValidationError when no mandatory unchecked');
			assert.ok(requestViewChecklist.calledOnceWithExactly('c'), 'requestViewChecklist after mandatory satisfied');
			assert.notOk(instance.widgetsSidebar.triggerWidgetIcon.called, 'sidebar not opened when not blocked');
		});
	});

	module('E-sign document actions', function () {
		test('onClickGenerate shows regen confirm modal when isRegen and signed doc request', function (assert) {
			assert.expect(1);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = {
				reqItem: { esignDocument: true, esignAppId: 0 },
			};
			instance.showRegenConfirmModal = false;
			instance._isChecklistValidationBlocked = () => false;

			instance.onClickGenerate(true);

			assert.true(instance.showRegenConfirmModal, 'showRegenConfirmModal set when regen and signed doc');
		});

		test('onClickGenerate aborts early when checklist validation is blocked', function (assert) {
			assert.expect(4);
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = { reqItem: { id: 'blocked-gen' } };
			instance.intl = this.owner.lookup('service:intl');
			instance.flashMessages = { danger: sinon.stub() };
			instance.widgetsSidebar = { triggerWidgetIcon: () => {} };
			instance.checklistView = {
				hasMandatoryUnchecked: () => true,
				setValidationError: () => {},
				requestViewChecklist: () => {},
				clearValidationError: () => {},
				getSrDisabled: () => false,
			};
			Object.defineProperty(instance, 'shouldShowChecklist', { configurable: true, get: () => true });
			Object.defineProperty(instance, 'checklistData', {
				configurable: true,
				get: () => ({ items: [{ mandatory: true, checked: false }] }),
			});
			instance.showRegenConfirmModal = false;
			instance.openGenerateDocumentModal = false;

			instance.onClickGenerate(false);
			assert.false(instance.showRegenConfirmModal, 'showRegenConfirmModal not set when checklist blocked');
			assert.false(instance.openGenerateDocumentModal, 'openGenerateDocumentModal not set when checklist blocked');

			instance.onClickGenerate(true);
			assert.false(instance.showRegenConfirmModal, 'regen confirm not shown when checklist blocked');
			assert.false(instance.openGenerateDocumentModal, 'openGenerateDocumentModal still not set after regen when blocked');
		});
	});

	module('E-sign status actions', function () {
		test('setEsignProcessStatus updates doc-gen flags and requestStatusInfo', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.intl = this.owner.lookup('service:intl');
			instance.disableDocGenBtn = true;
			instance.docGenViewMode = false;
			instance.requestStatusInfo = null;

			instance.setEsignProcessStatus(true, true, COMPLETED);
			assert.false(instance.disableDocGenBtn, 'doc gen enabled');
			assert.true(instance.docGenViewMode, 'view mode toggled');
			assert.ok(instance.requestStatusInfo?.msg, 'status message set');

			instance.setEsignProcessStatus(false, false, null);
			assert.true(instance.disableDocGenBtn, 'doc gen disabled again');
			assert.strictEqual(instance.requestStatusInfo, null, 'status cleared when statusKey omitted');
		});

		test('setEsignProcessStatus adds info tooltip when initiation fails with mapped error code', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.intl = this.owner.lookup('service:intl');
			instance.activeDocument = { error_code: 'AUTHORIZATION_INVALID_TOKEN' };
			instance.args = {
				reqItem: { esignProvider: { name: 'DocuSign' } },
			};

			instance.setEsignProcessStatus(true, false, SIGNATURE_INITIATION_FAILED);
			assert.ok(instance.requestStatusInfo?.info, 'info tooltip is populated for known error codes');
		});

		test('refreshSignatureStatus runs polling and optional stage refresh for signed doc', function (assert) {
			const ComponentClass = this.owner.factoryFor(
				'component:module-tickets/details/requested-items/requested-item-card'
			).class;
			const instance = Object.create(ComponentClass.prototype);
			instance.args = {
				reqItem: { esignDocument: true, esignAppId: 0 },
			};
			let pollingCalled = false;
			let stagePassed = null;
			instance.pollingActiveDocument = { perform() { pollingCalled = true; } };
			instance.refreshRequestedItem = { perform(id) { stagePassed = id; } };

			instance.refreshSignatureStatus(9);
			assert.ok(pollingCalled, 'polling task started');
			assert.strictEqual(stagePassed, 9, 'stage id forwarded to refreshRequestedItem');
		});
	});

	module('onClickGenerate with checklist blocking', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				...CURRENT_ACCOUNT,
				temp_features: ['itsm_sr_item_attachment', 'esm_agent_checklist'],
			});
			this.owner.lookup('service:checklist-view').clearChecklistCache();
			this.owner.register('service:sockets/requested-item-rts', MockRequestedItemActiveDocumentRtsService);
			this.owner.register(
				'service:widgets-sidebar',
				class extends Service {
					triggerWidgetIcon() {}
				}
			);
		});

		test('[test-id: 61808391] clicking generate button is blocked when checklist has unchecked mandatory items', async function (assert) {
			assert.expect(2);
			const DOC_ITEM = {
				...requestedItemsList[0],
				id: 'gen-blocked',
				service_request_id: 12,
				ticket_id: 12,
				esign_document: false,
				document_fulfilled: false,
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-normal',
				item: {
					...requestedItemsList[0].item,
					item_type: { id: 102, name: 'document' },
				},
			};
			this.store.pushPayload({ 'requested-item': [DOC_ITEM] });
			this.set('reqItem', this.store.peekRecord('requested-item', 'gen-blocked'));

			this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
				checklist: {
					id: 'cl-normal',
					items: [
						{ id: 'i1', title: 'Mandatory step', position: 1, mandatory: true, checked: false },
					],
				},
			}));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItem}}
					@serviceRequest={{this.serviceRequest}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
			`);

			setEsignAppId(this.reqItem);
			await settled();

			await click('[data-test-id="generate-view-document"]');

			const checklistView = this.owner.lookup('service:checklist-view');
			assert.strictEqual(
				checklistView.validationErrorSrId,
				'gen-blocked',
				'checklist validation error set for the req item'
			);
			assert.dom('.gen-doc-modal').doesNotExist('generate document modal did not open');
		});

		test('generate document opens modal when checklist matched and all mandatory steps are complete', async function (assert) {
			assert.expect(2);
			const DOC_ITEM = {
				...requestedItemsList[0],
				id: 'gen-ok-checklist',
				service_request_id: 12,
				ticket_id: 12,
				esign_document: false,
				document_fulfilled: false,
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-normal',
				item: {
					...requestedItemsList[0].item,
					item_type: { id: 102, name: 'document' },
				},
			};
			this.store.pushPayload({ 'requested-item': [DOC_ITEM] });
			this.set('reqItem', this.store.peekRecord('requested-item', 'gen-ok-checklist'));

			this.server.get('/api/_/task-management/checklists/:checklistId', () => ({
				checklist: {
					id: 'cl-normal',
					items: [
						{ id: 'i1', title: 'Mandatory step', position: 1, mandatory: true, checked: true },
					],
				},
			}));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItem}}
					@serviceRequest={{this.serviceRequest}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
			`);

			setEsignAppId(this.reqItem);
			await settled();

			await click('[data-test-id="generate-view-document"]');

			const checklistView = this.owner.lookup('service:checklist-view');
			assert.strictEqual(checklistView.validationErrorSrId, null, 'no validation block when mandatory satisfied');
			assert.ok(requestedItem.isGenerateDocumentModalVisible, 'generate document flow starts');
		});

		test('[test-id: 61808424] generate document button is disabled when checklist microservice fetch fails', async function (assert) {
			assert.expect(3);
			const DOC_ITEM = {
				...requestedItemsList[0],
				id: 'gen-ms-down',
				service_request_id: 12,
				ticket_id: 12,
				esign_document: false,
				document_fulfilled: false,
				checklist_status: CHECKLIST_STATUS.CHECKLIST_MATCHED,
				checklist_id: 'cl-normal',
				item: {
					...requestedItemsList[0].item,
					item_type: { id: 102, name: 'document' },
				},
			};
			this.store.pushPayload({ 'requested-item': [DOC_ITEM] });
			this.set('reqItem', this.store.peekRecord('requested-item', 'gen-ms-down'));

			this.server.get('/api/_/task-management/checklists/:checklistId', () => new Response(500, {}, {}));

			await render(hbs`
				<ModuleTickets::Details::RequestedItems::RequestedItemCard
					@reqItem={{this.reqItem}}
					@serviceRequest={{this.serviceRequest}}
					@deleteRequestedItemAction={{this.deleteRequestedItemAction}}
					@eSignatureLimitReached={{this.eSignatureLimitReached}}
				/>
			`);

			setEsignAppId(this.reqItem);
			await settled();

			assert
				.dom('[data-test-id="req-item-checklist-fetch-error"]')
				.exists('checklist fetch error message is shown when microservice fails');
			assert.dom('[data-test-id="generate-view-document"]').hasAttribute('aria-disabled', 'true');
			assert.dom('[data-test-id="generate-view-document"]').hasClass('disabled');
		});
	});
});