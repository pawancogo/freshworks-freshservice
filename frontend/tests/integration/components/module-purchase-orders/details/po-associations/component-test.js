import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitUntil, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import commonUtils from 'freshservice/utils/common';
import {
	SR_PERPAGE,
	TICKETSTATUSCODE
} from 'freshservice/constants/purchase-orders/details';
import { SERVICE_REQUEST_TICKET_PREFIX } from 'freshservice/constants/app-constants';
import { SR_TYPES, SR_TYPE_IDS, TICKET_TYPE_MAPPING } from 'freshservice/constants/ticket';
import AssociationsPage from 'freshservice/tests/pages/components/module-purchase-orders/details/po-associations'
import ticketFixtures from 'freshservice/mirage/fixtures/tickets';

const MOCK_DATA = {
	purchaseOrderIds: [41],
	ticketIds: [12, 27, 28],
	workspaceIds: [8],
	randomText: 'Random Text',
}

const TEST_USER = {
	privileges: ['create_and_edit_purchase_orders', 'manage_tickets'],
};

const TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
};

const ROUTER_STUB = {
	params: {
		po_id: MOCK_DATA.purchaseOrderIds[0],
	}
}

const findTickets = (arg) => {
	const ids = Array.isArray(arg) ? arg : [arg];
	return ticketFixtures.filter(({ id }) => ids.includes(id));
}

async function renderComponent(thisRef, properties = {}) {
	const purchaseOrder = properties.purchaseOrder || await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);

	setProperties(thisRef, {
		model: { purchaseOrder },
	});
	await render(hbs`<ModulePurchaseOrders::Details::PoAssociations @model={{this.model}} />`);
}

module('Integration | Component | module-purchase-orders | details | associations tab', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			sinon: getSinonContext(),
			router: this.owner.lookup('service:router'),
		});

		this.server.get('/api/_/tickets', () => ({ tickets: findTickets(MOCK_DATA.ticketIds) }));
		this.server.loadFixtures('po-associated-tickets');

		let mainRouter = this.owner.lookup('router:main');
		mainRouter.currentRoute = ROUTER_STUB;
		mainRouter.setupRouter();
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render associations tab with initial elements', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.ok(AssociationsPage.isAssociateBtn2Visible, "Associate button should be visible");
		assert.equal(
			AssociationsPage.associatedSRCards.length,
			this.server.db.poAssociatedTickets.length,
			"Associated Service requests count should match",
		);
	});

	test('Should render placeholder for no associated Service requests', async function (assert) {
		this.server.db.poAssociatedTickets.remove();

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.ok(AssociationsPage.isAssociateBtn1Visible, "Associate button should be visible");
		assert.ok(AssociationsPage.isNoAssociationsImgVisible, "Image was visible for empty Associations");
		assert.equal(
			AssociationsPage.noAssociationsLabel,
			this.intl.t('fs.purchase_orders.details.associations_tab.no_associations_found'),
			"label should match for empty Associations"
		);
	});

	test('Should show associate service requests Modal', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//open SR modal
		await AssociationsPage.clickAssociateBtn2();

		assert.ok(AssociationsPage.associateModal.isVisible, "Associate SR modal was visible");
		assert.equal(
			AssociationsPage.associateModal.title,
			this.intl.t('fs.purchase_orders.details.associations_tab.tab_title'),
			"Modal title should match",
		);
		assert.ok(
			AssociationsPage.associateModal.serviceRequestCards.length,
			SR_PERPAGE,
			"Rendered service requests length should match",
		);
	});

	test('Should render a proper Service request card details in associate modal', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//open SR modal
		await AssociationsPage.clickAssociateBtn2();

		const firstSR = ticketFixtures[0];
		const EXPECTED_TITLE = SERVICE_REQUEST_TICKET_PREFIX + firstSR.id + ' ' + firstSR.subject;
		const EXPECTED_STATUS = `${this.intl.t('fs.common.status')}: ${this.intl.t(TICKETSTATUSCODE[firstSR.status].value)}`;

		const firstSRCard = AssociationsPage.associateModal.serviceRequestCards[0];

		assert.ok(firstSRCard.isCheckBoxVisible, "SR Card Checkbox was visible");
		assert.equal(firstSRCard.title, EXPECTED_TITLE, "SR Card title should match");
		assert.equal(firstSRCard.status, EXPECTED_STATUS, "SR card status should match");
	});

	test('Should be able to search Service requests in associate modal', async function (assert) {
		const mockRequest = this.sinon.fake(() => ticketFixtures);
		this.server.get('/api/_/search/tickets_global_search', mockRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();

		await AssociationsPage.associateModal.fillSearchField('F');
		await AssociationsPage.associateModal.triggerKeyUpOnSearchField({ which: 13 });
		assert.notOk(mockRequest.calledOnce, "Search api was not called for less than 2 characters");

		await AssociationsPage.associateModal.fillSearchField(MOCK_DATA.randomText);
		await AssociationsPage.associateModal.triggerKeyUpOnSearchField({ which: 13 });
		await settled();

		assert.ok(mockRequest.calledOnce, "Search api was called for >=2 characters");
		const EXPECTED_QUERY_PARAMS = {
			page: '1',
			per_page: `${SR_PERPAGE}`,
			query: `"ticket_type_id:${SR_TYPE_IDS.join(',')}"`,
			search_term: `"${MOCK_DATA.randomText}"`,
		}
		assert.deepEqual(
			mockRequest.lastArg.queryParams,
			EXPECTED_QUERY_PARAMS,
			"Search api was called with proper query params",
		);
		assert.ok(
			AssociationsPage.associateModal.serviceRequestCards.length > 0,
			"SR cards should be visible",
		);
	});


	test('Should include all SR types in query_hash when loading tickets via tickets endpoint', async function (assert) {
		const mockRequest = this.sinon.fake(() => ({ tickets: findTickets(MOCK_DATA.ticketIds) }));
		this.server.get('/api/_/tickets', mockRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();
		await settled();

		const lastCallQueryParams = mockRequest.lastArg.queryParams;
		const queryHash = JSON.parse(lastCallQueryParams.query_hash);
		assert.equal(queryHash[0].condition, 'ticket_type', 'query_hash condition should be ticket_type');
		assert.equal(queryHash[0].operator, 'is_in', 'query_hash operator should be is_in');
		assert.deepEqual(queryHash[0].value, SR_TYPES, 'query_hash value should contain all SR types');
	});

	test('Should use all SR type IDs in loadMoreServiceRequest search path', async function (assert) {
		assert.expect(2);
		const page1Tickets = Array.from({ length: SR_PERPAGE }, (_, i) => ({
			...ticketFixtures[0],
			id: 1000 + i,
			display_id: 1000 + i,
			subject: `Generated Ticket ${i}`,
		}));
		const mockSearchRequest = this.sinon.fake(() => page1Tickets);
		this.server.get('/api/_/search/tickets_global_search', mockSearchRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();
		await AssociationsPage.associateModal.fillSearchField(MOCK_DATA.randomText);
		await AssociationsPage.associateModal.triggerKeyUpOnSearchField({ which: 13 });
		await settled();

		mockSearchRequest.resetHistory();

		await AssociationsPage.associateModal.scrollToBottom();
		await waitUntil(() => mockSearchRequest.called, { timeout: 2000 });
		await settled();

		assert.ok(mockSearchRequest.called, 'loadMore search request was triggered on scroll');
		assert.equal(
			mockSearchRequest.lastArg.queryParams.query,
			`"ticket_type_id:${SR_TYPE_IDS.join(',')}"`,
			'loadMore search should use all SR type IDs',
		);
	});

	test('Should display correct prefix for non-SR ticket types in associate modal', async function (assert) {
		const caseTicket = { ...ticketFixtures[0], id: 99, display_id: 99, type: 'Case', ticket_type: 'Case' };
		const queryTicket = { ...ticketFixtures[1], id: 100, display_id: 100, type: 'Query', ticket_type: 'Query' };
		const mockRequest = this.sinon.fake(() => ({ tickets: [caseTicket, queryTicket] }));
		this.server.get('/api/_/tickets', mockRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();
		await settled();

		const firstCard = AssociationsPage.associateModal.serviceRequestCards[0];
		const secondCard = AssociationsPage.associateModal.serviceRequestCards[1];
		assert.ok(firstCard.title.includes(`#${TICKET_TYPE_MAPPING['Case'].prefix}-`), `Case ticket should display #CASE- prefix`);
		assert.ok(secondCard.title.includes(`#${TICKET_TYPE_MAPPING['Query'].prefix}-`), `Query ticket should display #QUERY- prefix`);
	});

	test('Should display correct prefix for associated non-SR tickets', async function (assert) {
		this.server.db.poAssociatedTickets.update(
			this.server.db.poAssociatedTickets[0].id,
			{ ticket_type: 'Case' }
		);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const firstSR = this.server.db.poAssociatedTickets[0];
		const expectedPrefix = `#${TICKET_TYPE_MAPPING['Case'].prefix}-`;
		const firstSRCard = AssociationsPage.associatedSRCards[0];
		assert.ok(firstSRCard.title.includes(expectedPrefix + firstSR.display_id), 'Associated Case ticket should show #CASE- prefix');
	});

	skip('Should hit tickets api on clearing search field in associate modal', async function (assert) {
		const mockSearchRequest = this.sinon.fake(() => []);
		this.server.get('/api/_/search/tickets_global_search', mockSearchRequest);

		const mockTicketRequest = this.sinon.fake(() => ({
			tickets: findTickets(MOCK_DATA.ticketIds[0]),
		}))
		this.server.get('/api/_/tickets', mockTicketRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();

		await AssociationsPage.associateModal.fillSearchField(MOCK_DATA.randomText);
		await AssociationsPage.associateModal.triggerKeyUpOnSearchField({ which: 13 });

		assert.ok(mockSearchRequest.calledOnce, "Search api was called once");
		assert.ok(mockTicketRequest.calledTwice, "Tickets api was called twice");

		await AssociationsPage.associateModal.clearSearchText();

		// 2 extra calls caused by infinity loader.
		await waitUntil(() => mockTicketRequest.callCount === 4, { timeout: 2000 });
		assert.ok(true, "Tickets api was called 4 times");
	});

	test('Should show error on submit, if no service request is checked in associate modal', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//open SR modal
		await AssociationsPage.clickAssociateBtn2();

		//submit
		await AssociationsPage.associateModal.clickAssociate();

		assert.equal(
			AssociationsPage.associateModal.emptyAssociationErrorText,
			this.intl.t('fs.purchase_orders.details.associations_tab.associate_alert_msg'),
			"Association error should match",
		)
	});

	test('Should reset associate modal state on toggle', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();

		//search & select 1st SR
		await AssociationsPage.associateModal.fillSearchField(MOCK_DATA.randomText);
		await AssociationsPage.associateModal.triggerKeyUpOnSearchField({ which: 13 });
		await AssociationsPage.associateModal.serviceRequestCards[0].markChecked();

		await AssociationsPage.associateModal.cancelAssociate();
		await AssociationsPage.clickAssociateBtn2();

		assert.equal(AssociationsPage.associateModal.searchFieldText, '', "Search text should be empty");
		assert.equal(AssociationsPage.associateModal.serviceRequestCards[0].isChecked, false, "First SR card should be unchecked");
	});

	test('Should associate the service requests successfully', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake(() => ({ tickets: [] }));
		this.server.post('/api/_/purchase_orders/:id/tickets', mockRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//open SR modal
		await AssociationsPage.clickAssociateBtn2();

		//select first 2 SR
		await AssociationsPage.associateModal.serviceRequestCards[0].markChecked();
		await AssociationsPage.associateModal.serviceRequestCards[1].markChecked();
		await AssociationsPage.associateModal.serviceRequestCards[2].markChecked(); //check & uncheck 3rd item
		await AssociationsPage.associateModal.serviceRequestCards[2].markChecked();

		//submit
		await AssociationsPage.associateModal.clickAssociate();

		//assert
		assert.ok(mockRequest.calledOnce, "associate api was called once");
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify({ ticket_ids: MOCK_DATA.ticketIds.slice(0, 2) }),
			"associate api was called with proper request body",
		);
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.associations_tab.sr_associated')),
			"Success flash was called once with proper message",
		);
		assert.notOk(AssociationsPage.associateModal.isVisible, "SR modal was closed");
	});

	test('Should show error flash if associate Service request api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.post('/api/_/purchase_orders/:id/tickets', {}, 500);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		//open SR modal
		await AssociationsPage.clickAssociateBtn2();

		//select 1st SR
		await AssociationsPage.associateModal.serviceRequestCards[0].markChecked();

		//submit
		await AssociationsPage.associateModal.clickAssociate();

		assert.ok(errorFlash.calledOnce, "error flash was called once");
	});

	test('Should lazy load service requests in associate modal on scroll', async function (assert) {
		this.server.loadFixtures('tickets');
		this.server.get('/api/_/tickets', () => ({ tickets: this.server.db.tickets }));

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.clickAssociateBtn2();

		const prevSRCount = AssociationsPage.associateModal.serviceRequestCards.length;
		await AssociationsPage.associateModal.scrollToBottom();

		await waitUntil(() => prevSRCount < AssociationsPage.associateModal.serviceRequestCards.length, { timeout: 2000 });
		assert.ok(true, 'Service requests count was increased');
	});

	test('Should load associated service requests properly', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		const firstSR = this.server.db.poAssociatedTickets[0];
		const EXPECTED_TITLE = SERVICE_REQUEST_TICKET_PREFIX + firstSR.display_id + ' ' + firstSR.subject;
		const EXPECTED_STATUS = this.intl.t(TICKETSTATUSCODE[firstSR.status].value);
		const EXPECTED_CREATED_BY = firstSR.requester.name;
		const EXPECTED_RESPONDER_NAME = firstSR.responder_name;

		const firstSRCard = AssociationsPage.associatedSRCards[0];

		assert.equal(firstSRCard.title, EXPECTED_TITLE, "Title should match");
		assert.equal(firstSRCard.status, EXPECTED_STATUS, "Status should match");
		assert.equal(firstSRCard.createdBy, EXPECTED_CREATED_BY, "Created by should match");
		assert.equal(firstSRCard.responderName, EXPECTED_RESPONDER_NAME, "Responder name should match");
	});

	test('Should open ember details page on associated SR title click', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this);

		await AssociationsPage.associatedSRCards[0].clickTitle();

		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			['tickets.show.index', this.server.db.poAssociatedTickets[0].display_id],
			"Should call transitionTo with proper arguments"
		);
	});

	test('Should show confirmation modal on remove associated SR', async function (assert) {
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.associatedSRCards[0].removeAssociation();

		assert.ok(AssociationsPage.dissociateModal.isVisible, "Dissociate Modal should be visible");
		assert.equal(
			AssociationsPage.dissociateModal.title,
			`${this.intl.t('fs.purchase_orders.details.associations_tab.dissociate')}?`,
			"Modal title should match",
		);
		assert.equal(
			AssociationsPage.dissociateModal.warningText,
			`${this.intl.t('fs.purchase_orders.details.associations_tab.dissociate_alert_msg')}`,
			"Warning text should match",
		);
		const firstSR = this.server.db.poAssociatedTickets[0];
		assert.equal(
			AssociationsPage.dissociateModal.serviceRequestTitle,
			SERVICE_REQUEST_TICKET_PREFIX + firstSR.display_id + ' - ' + firstSR.subject,
			"Service request title should match",
		);
	});

	test('Should dissociate a SR successfully, after confirmation', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake();
		this.server.delete('/api/_/purchase_orders/:id/tickets', mockRequest);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.associatedSRCards[0].removeAssociation();
		await AssociationsPage.dissociateModal.clickDissociateBtn();

		assert.ok(mockRequest.calledOnce, "Remove SR api was called once");
		assert.deepEqual(
			mockRequest.lastArg.params,
			{ id: `${MOCK_DATA.purchaseOrderIds[0]}` },
			"Remove SR api was called with proper params",
		);
		assert.deepEqual(
			mockRequest.lastArg.queryParams,
			{ ticket_ids: `${this.server.db.poAssociatedTickets[0].display_id}` },
			"Remove SR api was called with proper query params",
		);
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.associations_tab.sr_dissociated')),
			"Success flash should be called once with proper dissociated message"
		);
	});

	test('Should show error flash if dissociate SR api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.delete('/api/_/purchase_orders/:id/tickets', {}, 500);

		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		await AssociationsPage.associatedSRCards[0].removeAssociation();
		await AssociationsPage.dissociateModal.clickDissociateBtn();

		assert.ok(
			errorFlash.calledOnce,
			"error flash was called once"
		);
	});

	test('Should show proper workspace logo for associated cards', async function (assert) {
		const workspace = await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);
		this.server.db.poAssociatedTickets.update(this.server.db.poAssociatedTickets[0].id, { workspace_id: MOCK_DATA.workspaceIds[0] });

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		await renderComponent(this);

		assert.equal(
			AssociationsPage.associatedSRCards[0].workspaceLogoText,
			workspace.name.substring(0, 2).toUpperCase(),
			"Workspace logo text should match",
		);
	});
})
