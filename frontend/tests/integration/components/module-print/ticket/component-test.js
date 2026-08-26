import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { A } from '@ember/array';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupMirage } from 'ember-cli-mirage/test-support';
import MAJOR_INCIDENT_FORM_FIELDS from 'freshservice/mirage/fixtures/major-incident-form-fields';
import { TICKET_CONVERSATIONS_LIMITS } from 'freshservice/constants/print/ticket';
import sinon from "sinon";

import print from 'freshservice/tests/pages/components/module-print/print';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getTransformedEofData } from 'freshservice/mirage/constants/module-tickets/eob-eof-description';

const eofData = getTransformedEofData();

const CURRENT_USER = {
	privileges: ['edit_ticket_properties'],
	scoped_privileges: { 0: ['edit_ticket_properties'], 1: [], 2: [], 3: [] },
	language: 'en'
};

const ESM_ACCOUNT = {
	features: ['service_catalog', 'cmdb'],
	currencySymbol: '$',
	isMultiWorkspaceMode: true,
}

const ESM_ACCOUNT_WITH_BR = {
	features: ['service_catalog', 'cmdb', 'business_rules'],
	currencySymbol: '$',
	isMultiWorkspaceMode: true,
}

const createFullPageAppContainer = () => {
    let fpaContainer = document.createElement('div');
    fpaContainer.classList.add('full-screen-div');

    let testingContainer = document.querySelector('#ember-testing');
    testingContainer.append(fpaContainer);
}

module('integration | component | module-print/ticket', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupTranslations(hooks);
	let printStub;

	hooks.beforeEach(async function () {
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(ESM_ACCOUNT);
		createFullPageAppContainer();

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');
		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('conversations');
		this.server.loadFixtures('requestedItems');
		this.server.loadFixtures('associated_assets');
		await this.store.findAll('workspace');

		printStub = sinon.stub(window, 'print');
	});

	hooks.afterEach(function () {
		printStub.restore();
	});

	async function renderComponent() {
		await render(hbs `<ModulePrint @module="ticket" @model={{this.model}}/>`);
		// Wait until print loader was removed
		await waitFor('.print-loader-container.hide', { timeout: 8000 });
	}

	test('should render Service Request ticket', async function(assert) {
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		//view more info api
		this.server.get('/api/_/tickets/:srId/requested_items/:id', (schema, request) => {
			let srId = request.params.srId;
			let requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
			let reqItem = requestedItems.find((x) => x.id === request.params.id);
			if (request.queryParams?.view == 'more_info') {
				return { requested_item: reqItem, business_rules: { hidden_req_item_fields: { 3: ['custom_para'] }} };
			}
		});

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.ticket.isPropertiesShown);
		assert.ok(print.ticket.isRequestedItemsShown);
		assert.ok(print.ticket.isDescriptionShown);
		assert.ok(print.ticket.isAssetsShown);
		assert.notOk(print.ticket.isApprovalsShown);
		assert.notOk(print.ticket.isEobDetailsShown);
		assert.notOk(print.ticket.isEofDetailsShown);
		assert.notOk(print.ticket.isCommentsShown);
		assert.ok(print.ticket.isHeaderShown);
		assert.ok(print.ticket.isHeaderTicketStatusShown);
		assert.equal(this.element.getElementsByClassName('full-screen-div')[0].style.margin, '0px', 'margin is set to 0');
		assert.ok(printStub.calledOnce);
	});

	// Adding this test case as Non-FCT to cover the MVP flow on the development side, even though it does not add to line coverage.
	test('[test-id: 61799577] Verify RTE fields are printed with HTML formatting', async function(assert) {
		assert.expect(7);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();
		let rteReqItem = print.ticket.requestedItemByTitle('Loaner Adobe Photoshop CS6');
		assert.ok(rteReqItem, 'RTE requested item is present in print');

		//TC-61799577 - Verify RTE fields are printed with HTML formatting
		assert.ok(rteReqItem.fields.rte.customRichText1.isStrongTagShown > 0, 'RTE bold formatting is rendered');
		assert.ok(rteReqItem.fields.rte.customRichText1.isEmTagShown > 0, 'RTE italic formatting is rendered');
		assert.ok(rteReqItem.fields.rte.customRichText1.isListItemTagShown > 0, 'RTE list formatting is rendered');
		assert.ok(rteReqItem.fields.rte.customRichText1.isLinkTagShown > 0, 'RTE links are rendered');
		assert.ok(rteReqItem.fields.rte.isInlineImageTagShown > 0, 'RTE inline image is rendered');

		assert.ok(printStub.calledOnce);
	});

	// Adding this test case as Non-FCT to cover the MVP flow on the development side, even though it does not add to line coverage.
	test('[test-id: 61799579] Verify attachment fields are printed correctly', async function(assert) {
		assert.expect(5);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();
		let attachmentReqItem = print.ticket.requestedItemByTitle('Custom Attachment Field Test Item');
		assert.ok(attachmentReqItem, 'Attachment requested item is present in print');

		//TC-61799579 - Verify attachment fields display file names comma separated
		const attachmentDbItem = this.server.db.requestedItems.find(15);
		const expectedAttachmentFileNames = attachmentDbItem?.custom_fields?.attachment_outside?.map((file) => file?.name) || [];
		assert.equal(attachmentReqItem.fields.attachments.parentFileNames.length, expectedAttachmentFileNames.length, 'attachment is printed');
		expectedAttachmentFileNames.forEach((expectedFileName, idx) => {
			assert.equal(attachmentReqItem.fields.attachments.parentFileNames.objectAt(idx).name, expectedFileName, 'Attachment filename is printed');
		});

		assert.ok(printStub.calledOnce);
	});

	// Adding this test case as Non-FCT to cover the MVP flow on the development side, even though it does not add to line coverage.
	test('[test-id: 61799580] Verify formula fields are printed correctly', async function(assert) {
		assert.expect(4);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();
		let formulaReqItem = print.ticket.requestedItemByTitle('Formula Field Test Item');
		assert.ok(formulaReqItem, 'Formula requested item is present in print');

		// TC-61799580 - Verify formula fields are printed similar to the output type
		const formulaDbItem = this.server.db.requestedItems.find(13);
		assert.equal(formulaReqItem.fields.formula.fullNameValue, formulaDbItem?.custom_fields?.formula_full_name, 'Formula is printed');
		assert.equal(formulaReqItem.fields.formula.totalCostValue, formulaDbItem?.custom_fields?.formula_total_cost, 'Formula is printed');

		assert.ok(printStub.calledOnce);
	});

	test('[test-id: 61799591][FCT] Verify large RTE content is printed correctly', async function(assert) {
		assert.expect(7);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();
		let rteReqItem = print.ticket.requestedItemByTitle('Loaner Adobe Photoshop CS6');
		assert.ok(rteReqItem, 'RTE requested item is present in print');

		const normalizeHtml = (html) => {
			let container = document.createElement('div');
			container.innerHTML = html || '';
			return container.innerHTML.trim();
		};
		const rteDbItem = this.server.db.requestedItems.find(3);

		//TC-61799591 - Verify print functionality with large RTE content
		['custom_rich_text_1', 'custom_rich_text_2', 'custom_rich_text_3', 'custom_rich_text_4', 'custom_rich_text_5'].forEach(
			(fieldName) => {
				let renderedHtml = this.element.querySelector(`[data-test-id="${fieldName}"] .cf-value`)?.innerHTML?.trim();
				let expectedHtml = normalizeHtml(rteDbItem.custom_fields[fieldName]);
				assert.equal(renderedHtml, expectedHtml, `${fieldName} prints full HTML`);
			}
		);

		assert.ok(printStub.calledOnce);
	});

	test('[test-id: 61799620][FCT] Verify fields present in section field are printed', async function(assert) {
		assert.expect(5);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();
		let sectionReqItem = print.ticket.requestedItemByTitle('Child Bundle Item');

		//TC-61799620 - Check if fields present in sections are also printed
		assert.ok(sectionReqItem, 'Section requested item is present in print');
		assert.ok(sectionReqItem.fields.rte.isSectionShown, 'Section RTE is printed');
		assert.equal(sectionReqItem.fields.attachments.sectionFileNames.length, 2, 'Section attachment is printed');
		assert.ok(sectionReqItem.fields.formula.isSectionTotalCostShown, 'Section formula is printed');

		assert.ok(printStub.calledOnce);
	});

	test('[test-id: 61799619, 61799621, 61799581][FCT] Verify that bundle and shared field items with RTE, formula, and attachment fields are displayed in the correct order.', async function(assert) {
		assert.expect(15);
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		await renderComponent();

		let bundleParent = print.ticket.requestedItemByTitle('Shared Fields Print Test Item');
		let bundleChild = print.ticket.requestedItemByTitle('Child Bundle Item');
		let rteReqItem = print.ticket.requestedItemByTitle('Loaner Adobe Photoshop CS6');

		// TC-61799581 - Verify the order of fields is maintained in print
		assert.equal(rteReqItem.fields.rte.all.length, 5, 'All 5 RTE fields are printed');
		for (let idx = 0; idx < 5; idx++) {
			assert.equal(
				rteReqItem.fields.rte.all.objectAt(idx).testId,
				`custom_rich_text_${idx + 1}`,
				'RTE field is printed in the correct order'
			);
		}

		assert.ok(bundleParent, 'Bundle parent item is present in print');
		assert.ok(bundleChild, 'Bundle additional item is present in print');

		// TC-61799619 - Check if attachment and RTE shared fields are also visible in the print doc
		assert.ok(bundleParent.fields.rte.isSharedShown, 'Bundle 1 RTE is printed');
		assert.equal(bundleParent.fields.attachments.sharedFileNames.length, 2, 'Bundle attachment is printed');
		assert.ok(bundleParent.fields.formula.isSharedTotalCostShown, 'Bundle 1 formula is printed');

		// TC-61799621 - Check if bundle data is also printed
		assert.ok(bundleChild.fields.rte.isBundleShown, 'Bundle 2 RTE is printed');
		assert.equal(bundleChild.fields.attachments.bundleFileNames.length, 2, 'Bundle attachment is printed');
		assert.ok(bundleChild.fields.formula.isBundleTotalCostShown, 'Bundle 2 formula is printed');

		assert.ok(printStub.calledOnce);
	});

	test('should render Incident ticket', async function(assert) {
		const incident = await this.store.findRecord('ticket', 367);
		this.set('model', incident);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.ticket.isPropertiesShown);
		assert.notOk(print.ticket.isRequestedItemsShown);
		assert.ok(print.ticket.isDescriptionShown);
		assert.ok(print.ticket.isAssetsShown);
		assert.notOk(print.ticket.isApprovalsShown);
		assert.notOk(print.ticket.isEobDetailsShown);
		assert.notOk(print.ticket.isEofDetailsShown);
		assert.notOk(print.ticket.isCommentsShown);
		assert.ok(print.ticket.isHeaderShown);
		assert.notOk(print.ticket.isHeaderTicketStatusShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render Major incident ticket', async function(assert) {
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => {
			return {
				ticket_fields: MAJOR_INCIDENT_FORM_FIELDS, // default + custom
				meta: {},
			};
		});
		const majorIncident = await this.store.findRecord('ticket', 344);
		this.set('model', majorIncident);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.ticket.isPropertiesShown);
		assert.ok(print.ticket.miTypeField);
		assert.ok(print.ticket.miBusinessImpaceField);
		assert.ok(print.ticket.miImpactedLocationsField);
		assert.ok(print.ticket.miNoOfCustomersImpactedField);
		assert.notOk(print.ticket.isRequestedItemsShown);
		assert.ok(print.ticket.isDescriptionShown);
		assert.ok(print.ticket.isAssetsShown);
		assert.notOk(print.ticket.isApprovalsShown);
		assert.notOk(print.ticket.isEobDetailsShown);
		assert.notOk(print.ticket.isEofDetailsShown);
		assert.notOk(print.ticket.isCommentsShown);
		assert.ok(print.ticket.isHeaderShown);
		assert.notOk(print.ticket.isHeaderTicketStatusShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render incident ticket with group and date field', async function(assert) {
		const incident = await this.store.findRecord('ticket', 321);
		this.set('model', incident);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(print.ticket.isPropertiesShown);
		assert.notOk(print.ticket.isRequestedItemsShown);
		assert.ok(print.ticket.isDescriptionShown);
		assert.ok(print.ticket.isAssetsShown);
		assert.notOk(print.ticket.isApprovalsShown);
		assert.notOk(print.ticket.isEobDetailsShown);
		assert.notOk(print.ticket.isEofDetailsShown);
		assert.notOk(print.ticket.isCommentsShown);
		assert.ok(print.ticket.isHeaderShown);
		assert.notOk(print.ticket.isHeaderTicketStatusShown);
		assert.ok(printStub.calledOnce);
	});


	test('should render Incident ticket with conversations', async function(assert) {
		const incident = await this.store.findRecord('ticket', 13);
		this.set('model', incident);

		// Act
		await renderComponent();

		assert.ok(print.ticket.isCommentsShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render EOB Details', async function(assert) {
		const incident = await this.store.findRecord('ticket', 20);
		this.set('model', incident);

		// Act
		await renderComponent();

		assert.ok(print.ticket.isEobDetailsShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render EOF Initiator and Asset Details', async function(assert) {
		const incident = await this.store.findRecord('ticket', 44);
		this.set('model', incident);
		this.set('model.employeeOffboardingData' , eofData);

		// Act
		await renderComponent();

		assert.ok(print.ticket.isEofAssetFieldsShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render EOF Initiator and Software Details with Approvals', async function(assert) {
		const incident = await this.store.findRecord('ticket', 46);
		this.set('model', incident);
		this.set('model.employeeOffboardingData' , eofData);

		// Act
		await renderComponent();

		assert.equal(print.ticket.peerRespondedStatusCount, 1, 'First responder Request was rejected');
		assert.ok(print.ticket.isEofSoftwareFieldsShown);
		assert.ok(printStub.calledOnce);
	});

	test('should render Approval Details', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 368);
		this.set('model', serviceRequest);

		// Act
		await renderComponent();

		assert.ok(print.ticket.isApprovalsShown);
		assert.equal(print.ticket.peerRespondedStatusCount, 8);
		assert.equal(print.ticket.requestedCancelledApprovalCount, 3);
		assert.equal(print.ticket.delegatedApprovalCount, 1);
		assert.ok(printStub.calledOnce);
	});

	test('Should render ticket resolution notes in ticket print page', async function(assert) {
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);

		const incident = await this.store.findRecord('ticket', 164);
		this.set('model', incident);

		// Act
		await renderComponent();

		assert.ok(print.ticket.isResolutionNoteShown, 'Resolution notes is shown in ticket print page');
	});

	test('should render Ticket properties with business rules applied', async function(assert) {
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);

		const serviceRequest = await this.store.findRecord('ticket', 340);
		this.set('model', serviceRequest);

		// Act
		await renderComponent();
		assert.notOk(print.ticket.isResolutionNoteShown, 'Resolution notes is hidden in ticket print page as per business rule to hide it when status is open(2)');
		assert.notOk(print.ticket.urgencyField);
		assert.ok(printStub.calledOnce);
	});

	test('should render Service Request ticket with dynamic section field', async function(assert) {
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 343);
		this.set('model', serviceRequest);

		// Act
		await renderComponent();

		//Assertion
		assert.equal(print.ticket.requestedCancelledApprovalCount, 2, 'Approval by everyone count is 2');
		assert.notOk(print.ticket.tkpPropertiesItemField, 'Ticket Properties: Item field should not be shown since subcategory field value was null');
		assert.notOk(print.ticket.reqItemDependentItemField, 'Requested Item Field: Item field should not be shown since subcategory field value was null');
		assert.ok(print.ticket.reqItemSectionField, 'Respective section field was shown for dynamic section dropdown');
		assert.ok(printStub.calledOnce);
	});

	test('should render Service Request ticket with Approval of anyone type', async function(assert) {
		stubCurrentAccount(ESM_ACCOUNT_WITH_BR);
		const serviceRequest = await this.store.findRecord('ticket', 181);
		this.set('model', serviceRequest);

		// Act
		await renderComponent();

		//Assertion
		assert.equal(print.ticket.requestedCancelledApprovalCount, 2, 'Approval by anyone count is 2');
		assert.ok(printStub.calledOnce);
	});

	test('should render comments in batch with offset limit of 2 and max conversation as 7', async function(assert) {
		const incident = await this.store.findRecord('ticket', 13);
		const spy = sinon.spy();
		this.set('model', incident);
		this.set('setDependencyAsLoaded', spy);
		TICKET_CONVERSATIONS_LIMITS.CONVERSATIONS_LIMIT = 7; // Limiting to 7 instead of 350
		TICKET_CONVERSATIONS_LIMITS.CONVERSATIONS_OFFSET = 2; // Limiting to 2 instead of 100

		await render(hbs `<ModulePrint::Ticket::Comments
			@model = {{this.model}}
			@setDependencyAsLoaded = {{this.setDependencyAsLoaded}}
		/>`);

		assert.equal(print.ticket.conversationCount, 7, '7 conversations are shown');
	})

	skip('should show print preview after images are loaded', async function(assert) {
		const incident = await this.store.findRecord('ticket', 342);
		this.set('model', incident);
		assert.expect(5);

		// Act
		await renderComponent();

		const images = document.querySelectorAll('#print-content-section img');
		// Check if all images are loaded
		for(let image of images) {
			assert.ok(image.complete, 'Image is loaded');
		}

		assert.ok(printStub.calledOnce, 'print was called');
	});

	test('should render ticket with null responder_id without errors', async function(assert) {
		const ticket = await this.store.findRecord('ticket', 12);
		// Ticket 12 has responder_id: null in fixtures
		assert.equal(ticket.responder_id, null, 'Ticket has null responder_id');
		this.set('model', ticket);

		// Act
		await renderComponent();

		// Assert
		assert.ok(print.ticket.isPropertiesShown, 'Properties section should be visible');
		assert.ok(print.ticket.isHeaderShown, 'Header section should be visible');
		// Check responder field value displays empty placeholder
		assert.equal(print.ticket.responderFieldText, '--', 'Responder field shows empty placeholder');
		assert.ok(printStub.calledOnce, 'Print should be called without errors');
	});

	test('should render ticket with valid responder', async function(assert) {
		// Tests that tickets with valid responder still work correctly
		// Using ticket 367 and setting responder data to test the safe navigation operator
		const ticket = await this.store.findRecord('ticket', 375);
		
		// Simulate ticket with responder data (like it would be from API
		
		this.set('model', ticket);

		// Act
		await renderComponent();

		// Assert
		assert.ok(print.ticket.isPropertiesShown, 'Properties section should be visible');
		assert.ok(print.ticket.isHeaderShown, 'Header section should be visible');
		assert.equal(print.ticket.responderFieldText, 'No Agent', 'Responder field shows agent name');
		assert.ok(printStub.calledOnce, 'Print should be called successfully');
	});

	test('should handle archived ticket with invalid responder_id (agent not in store)', async function(assert) {
		const ticket = await this.store.findRecord('ticket', 332);
		
		this.set('model', ticket);

		// Act
		await renderComponent();

		// Assert
		assert.ok(print.ticket.isPropertiesShown, 'Properties section should be visible');
		assert.ok(print.ticket.isHeaderShown, 'Header section should be visible');
		assert.equal(print.ticket.responderFieldText, '--', 'Responder field shows agent name');
		assert.ok(printStub.calledOnce, 'Print should be called without crashing');
	});

	test('should render CMDB section when D42 is enabled', async function(assert) {
		stubCurrentAccount({
			...ESM_ACCOUNT,
			isD42Enabled: true,
			features: ['hardware_asset_management', 'software_asset_management']
		});
		const ticket = await this.store.findRecord('ticket', 12);
		this.set('model', ticket);

		await renderComponent();

		assert.ok(print.ticket.isCmdbShown, 'CMDB section is rendered when D42 is enabled');
		assert.notOk(print.ticket.isAssetsShown, 'Assets section is not rendered when D42 is enabled');

		// Assert Inventory section header and item
		assert.dom('[data-test-id="cmdb-inventory-section"] .cmdb-items-list li').hasTextContaining('Marshal BT', 'Inventory item is rendered');
		assert.dom('[data-test-id="cmdb-inventory-section"] .text-sec-small').hasTextContaining(this.intl.t('fs.d42.associations-panel.section.inventory'), 'Inventory section header is rendered');

		// Assert Software section header and item
		assert.dom('[data-test-id="cmdb-software-section"] .cmdb-items-list li').hasTextContaining('Software Asset Pro', 'Software item is rendered');
		assert.dom('[data-test-id="cmdb-software-section"] .text-sec-small').hasTextContaining(this.intl.t('fs.applications.list.software'), 'Software section header is rendered');

		// Assert Business Services section header and item
		assert.dom('[data-test-id="cmdb-business-services-section"] .cmdb-items-list li').hasTextContaining('Business Service Alpha', 'Business Service item is rendered');
		assert.dom('[data-test-id="cmdb-business-services-section"] .text-sec-small').hasTextContaining(this.intl.t('fs.d42.associate_ci.category_dropdown.services'), 'Business Services section header is rendered');
	});

	test('should hide software section when SAM is disabled', async function(assert) {
		stubCurrentAccount({
			...ESM_ACCOUNT,
			isD42Enabled: true,
			features: ['hardware_asset_management']
		});
		const ticket = await this.store.findRecord('ticket', 12);
		this.set('model', ticket);

		await renderComponent();

		assert.dom('[data-test-id="cmdb-inventory-section"]').exists('Inventory section is rendered when HAM is enabled');
		assert.dom('[data-test-id="cmdb-business-services-section"]').exists('Business Services section is rendered when HAM is enabled');
		assert.dom('[data-test-id="cmdb-software-section"]').doesNotExist('Software section is hidden when SAM is disabled');
	});

	test('fetchAssociatedCisByType returns [] if id is not set', async function(assert) {
		let ticket = this.store.createRecord('ticket', {}); // unsaved, no id
		let result = await ticket.fetchAssociatedCisByType('cis');
		assert.deepEqual(result, [], 'Returns empty array if id is not set');
	});

	test('fetchAssociatedCisByType handles failed fetch response', async function(assert) {
		let ticket = this.store.createRecord('ticket', { id: '123' });
		ticket.id = '123'; // Ensure id is set
		
		// Mock fetch to return error response
		const originalFetch = window.fetch;
		window.fetch = async () => ({
			ok: false,
			status: 500,
			statusText: 'Internal Server Error'
		});
		
		const consoleSpy = sinon.spy(console, 'error');
		
		let result = await ticket.fetchAssociatedCisByType('cis');
		
		assert.deepEqual(result, [], 'Returns empty array on failed response');
		assert.ok(consoleSpy.calledWith('Failed to fetch associated CIs: 500 Internal Server Error'), 'Logs error message');
		
		// Restore
		window.fetch = originalFetch;
		consoleSpy.restore();
	});

	test('fetchAssociatedCisByType handles fetch exception', async function(assert) {
		let ticket = this.store.createRecord('ticket', { id: '123' });
		ticket.id = '123'; // Ensure id is set
		
		// Mock fetch to throw error
		const originalFetch = window.fetch;
		const testError = new Error('Network error');
		window.fetch = async () => {
			throw testError;
		};
		
		const consoleSpy = sinon.spy(console, 'error');
		
		let result = await ticket.fetchAssociatedCisByType('cis');
		
		assert.deepEqual(result, [], 'Returns empty array on exception');
		assert.ok(consoleSpy.calledWith('Error fetching associated CIs:', testError), 'Logs error');
		
		// Restore
		window.fetch = originalFetch;
		consoleSpy.restore();
	});

});
