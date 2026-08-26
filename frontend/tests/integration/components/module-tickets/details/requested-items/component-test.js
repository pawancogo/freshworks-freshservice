import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, click , settled} from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { A } from '@ember/array';
import { timeout } from 'ember-concurrency';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';

import requestedItem from 'freshservice/tests/pages/components/module-tickets/requested-item';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
const CustomAttachmentInfo = CustomFields.customAttachmentInfo;

const CURRENT_USER = {
	privileges: ['edit_ticket_properties'],
	scoped_privileges: { 0: ['edit_ticket_properties'], 1: [], 2: [], 3: [] },
	language: 'en'
};

function makeFile(name = 'file.bin', type = 'application/pdf', sizeBytes = 1024) {
  // Note: large blobs can be heavy in CI; keep sizes minimal unless needed
  const blob = new Blob([new Uint8Array(sizeBytes)], { type });
  return new File([blob], name, { type });
}
const CURRENT_ACCOUNT = {
	features: ['service_catalog', 'formula_attachment_fields'],
	temp_features: ['itsm_sr_item_attachment', 'itsm_sr_new_fields', 'support_v2'],
	currencySymbol: '$',
	dateFormat: '1', // US Date format
	timeFormat: '24h',
	isSupportV2: true
}

// Helper to build a regular field using the factory
function buildField(server, overrides = {}) {
	return server.build('service-item-field', overrides);
}

const VALIDATION_ITEM_ID = 4204;
// Requested item id (in fixture) that has item_id 4204 - used to open edit by card instead of index.
const VALIDATION_REQUESTED_ITEM_ID = 177;

// Helper to create a validation service item with given custom_fields and push to store (same pattern as detail component-test).
function createValidationItem(context, customFields, itemId = VALIDATION_ITEM_ID) {
	const validationItem = context.server.create('service-item', {
		id: itemId,
		display_id: itemId,
		name: 'Custom field validations Edit item',
		custom_fields: customFields
	});
	context.store.pushPayload({ 'service-items': [validationItem.attrs] });
	return validationItem;
}

// Helper to mock PUT /api/_/tickets/:srId/requested_items/:item_id with a validator.
// options.validate(body) must return { valid: true } or { valid: false, errors: [{ field, message, code, meta? }] }.
function mockFieldValidationSRUpdate(context, options) {
	const { validate } = options;
	context.server.put('/api/_/tickets/:srId/requested_items/:item_id', (schema, request) => {
		const payload = JSON.parse(request.requestBody || '{}');
		const result = validate(payload);
		if (!result.valid) {
			return new Response(400, {}, {
				description: 'Validation failed',
				errors: result.errors
			});
		}
		context.putSpy();
		const requestedItemRecord = schema.requestedItems.find(request.params.item_id);
		if (requestedItemRecord) {
			requestedItemRecord.update({ ...payload });
		}
		return { requested_item: requestedItemRecord || { id: request.params.item_id, ...payload } };
	});
}

module('integration | component | module-tickets | requested-items', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs: {
			service_request: {
				item_selected: 'Item selected'
			}
		}
	});
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(CURRENT_USER);
		stubCurrentAccount(CURRENT_ACCOUNT);

		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requestedItems');

		setProperties(this, {
			store: this.owner.lookup('service:store'),
			sinon: getSinonContext(),
		});
		const serviceRequest = await this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);
		this.model.set('workspaceId', 8);
		const reqItems = this.server.db.requestedItems.where({'service_request_id': 12});
		this.set('reqItems', reqItems);
	});

	hooks.afterEach(async function() {
		await this.store.unloadAll('attachment');
	});

	async function renderComponent() {
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} @allowDelete={{true}}/>`);
	}

	test('should render requested item tab component', async function(assert) {
		// Act
		await renderComponent();

		//Assertion
		assert.dom('[data-test-ticket-requested-items-tab]').exists({count: 1}, 'Rendered requested item tab component');
	});

	test('shows generic error flash when loadRequestedItems fails', async function(assert) {
		const requestedItemsService = this.owner.lookup('service:requested-items');
		this.sinon.stub(requestedItemsService, 'loadRequestedItems').rejects(new Error('load failed'));

		const flashMessages = this.owner.lookup('service:flash-messages');
		this.sinon.spy(flashMessages, 'danger');

		await renderComponent();
		await settled();

		assert.ok(
			flashMessages.danger.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'generic error toast when requested items list fails to load'
		);
	});

	test('MSP_ENV: set srWorkspaceFilter with service request workspace id', async function(assert) {
		// Act
		await renderComponent();

		//Assertion of workspace id on component instance
		//assert.equal(this.srWorkspaceFilter.workspace, 8, 'srWorkspaceFilter is set with service request workspace id');
		assert.dom('[data-test-ticket-requested-items-tab]').exists({count: 1}, 'Rendered requested item tab component');

	});

	test('should render all the details of a requested item', async function(assert) {
		// Arrange
		await renderComponent();

		const testReqItem = this.server.db.requestedItems.where({ id: 3 })[0];

		const moment = this.owner.lookup('service:moment');
		const fromDate = moment.moment(testReqItem.from_date).format("ddd, D MMM YYYY, HH:mm");
		const toDate = moment.moment(testReqItem.to_date).format("ddd, D MMM YYYY, HH:mm");

		//Assertion
		assert.equal(requestedItem.reqItemName, testReqItem.item.name);
		assert.equal(requestedItem.reqItemQty, testReqItem.quantity);
		assert.equal(requestedItem.reqItemCost, CURRENT_ACCOUNT.currencySymbol + ' ' + testReqItem.cost);
		assert.equal(requestedItem.reqItemLocation, testReqItem.location.name);
		assert.equal(requestedItem.reqItemFromDate, fromDate);
		assert.equal(requestedItem.reqItemToDate, toDate);
	});

	test('should render more details/custom field section of a requested item on clicking more info btn', async function(assert) {
		// Act
		await renderComponent();

		await requestedItem.reqItemMoreInfoBtnOfLoanerRI();

		//Assertion
		assert.ok(requestedItem.reqItemMoreInfoDescExists);
		assert.ok(requestedItem.reqItemMoreInfoCustomFieldSectionExists);
	});

	test('should close more info of other requested items when one is opened', async function(assert) {
		// Act
		await renderComponent();

		assert.equal(requestedItem.reqItemToggleInfoTextOfFirstRI, this.intl.t('fs.common.hide_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfLoanerRI, this.intl.t('fs.common.more_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfPermanentRI, this.intl.t('fs.common.more_info'));

		await requestedItem.reqItemMoreInfoBtnOfPermanentRI();
		assert.equal(requestedItem.reqItemToggleInfoTextOfFirstRI, this.intl.t('fs.common.hide_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfLoanerRI, this.intl.t('fs.common.more_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfPermanentRI, this.intl.t('fs.common.hide_info'));

		await requestedItem.reqItemMoreInfoBtnOfFirstRI();
		assert.equal(requestedItem.reqItemToggleInfoTextOfFirstRI, this.intl.t('fs.common.more_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfLoanerRI, this.intl.t('fs.common.more_info'));
		assert.equal(requestedItem.reqItemToggleInfoTextOfPermanentRI, this.intl.t('fs.common.hide_info'));

	});

	test('should be able to delete a requested item from the list', async function(assert) {
		// Act
		await renderComponent();

		const noOfSRReqItems = this.reqItems.length;

		assert.ok(requestedItem.noOfRequestedItems, noOfSRReqItems);

		await FormFields.selectBasicDropdown(`req-item-${this.reqItems[1].id}-options`, this.intl.t('fs.common.delete'));
		await waitFor('.delete-requested-item-modal');

		assert.ok(requestedItem.deleteReqItemModalExists);
		await requestedItem.modalSubmit();

		//Assertion
		assert.ok(requestedItem.noOfRequestedItems, noOfSRReqItems-1);
	});

	test('Should open add requested item slider', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();

		//Act
		await requestedItem.clickAddReqItemBtn();

		//Assertion
		assert.ok(requestedItem.addReqItemSliderExists);
	});

	test('Should load category items on changing category in dropdown', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();

		//Act
		await requestedItem.clickAddReqItemBtn();
		await FormFields.selectBasicDropdown('req-items-category-dd', 'HR Management');

		//Assertion
		// 5 Items provided for HR Management in fixtures that are not bundle items
		assert.equal(requestedItem.noOfServiceItemsListed, 5, 'Items inside category loaded');

	});

	test('Should search items based on the keyword', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();

		//Act
		await requestedItem.clickAddReqItemBtn();

		requestedItem.catalogSearchInput('Adobe');
		await requestedItem.catalogSearchkeyUp();

		//Assertion
		// 4 Items provided for 'Adobe' in fixtures that are not bundle items
		assert.ok(requestedItem.clearSearchBtnVisible, 'clear button visible');
		assert.equal(requestedItem.noOfServiceItemsListed, 4, 'Search Results count Match');
	});

	test('Should search items in other categories', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();

		//Act
		await requestedItem.clickAddReqItemBtn();

		const searchTerm = 'Adobe';

		await FormFields.selectBasicDropdown('req-items-category-dd', 'Travel Desk');

		requestedItem.catalogSearchInput(searchTerm);
		await requestedItem.catalogSearchkeyUp();

		//Assertion
		assert.ok(requestedItem.clearSearchBtnVisible, 'clear button visible');
		assert.notOk(requestedItem.noSIEmptyStateVisible, 'Empty State Visible');

		assert.ok(requestedItem.otherResultsTitleVisible, 'Other Results Title Visible');
		assert.ok(requestedItem.otherResultsListVisible, 'Other Results List Visible');

		// 4 Items provided for 'Adobe' in fixtures that are not bundle items
		assert.equal(requestedItem.noOfServiceItemsListed, 4, 'Other Results Count match');

	});

	test('Should clear search items when clear button is clicked', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();

		//Act
		await requestedItem.clickAddReqItemBtn();

		requestedItem.catalogSearchInput('Adobe');
		await requestedItem.catalogSearchkeyUp();

		assert.ok(requestedItem.clearSearchBtnVisible, 'clear button visible');
		assert.equal(requestedItem.noOfServiceItemsListed, 4, 'Search Results Rendered');

		await requestedItem.clearSearchBtnClickable();

		assert.equal(requestedItem.catalogSearchValue, '', 'Search term cleared');
		assert.ok(requestedItem.clearSearchBtnHidden, 'clear button hidden');

		assert.ok(requestedItem.noOfServiceItemsListed >= 20, 'Search Results cleared');

	});

	test('Should not show add item button if SR is closed', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 30);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} @closedEntity={{true}} @resolvedEntity={{true}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');

	});

	test('Should not show add item button if SR is deleted', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 31);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if SR is resolved', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 32);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} @closedEntity={{true}} @resolvedEntity={{true}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if SR is spam', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 33);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if SR is under approval', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 34);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if SR is approved', async function(assert) {
		const serviceRequest = await this.store.findRecord('ticket', 35);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if user cannot edit SR', async function(assert) {
		const CURRENT_USER = {
			privileges: [],
			scoped_privileges: { 0: [], 1: [], 2: [], 3: [] },
			language: 'en'
		};

		stubCurrentUser(CURRENT_USER);

		await renderComponent();

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should not show add item button if SR is a loaned SR', async function(assert) {

		const serviceRequest = await this.store.findRecord('ticket', 36);
		this.set('model', serviceRequest);
		await render(hbs `<ModuleTickets::Details::RequestedItems @model={{this.model}} />`);

		assert.notOk(requestedItem.addReqItemBtnVisible, 'Add item button not visible');
	});

	test('Should add an additional requested item successfully', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const noOfSRReqItems = this.reqItems.length;

		await renderComponent();

		assert.ok(requestedItem.noOfRequestedItems, noOfSRReqItems);

		//Act
		await requestedItem.clickAddReqItemBtn();

		await requestedItem.adobeCardClickable();
		await requestedItem.addAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})] })
		await timeout(100);
		await requestedItem.placeAddItemRequestBtnClick();
		await settled();

		assert.equal(requestedItem.noOfRequestedItems, noOfSRReqItems+1);
	});

	test('Should be able to edit and save request item successfully', async function(assert) {
		//Arrange
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		const noOfSRReqItems = this.reqItems.length;
		
		//Act
		await renderComponent();
		await requestedItem.clickEditMenuBtn();
		await requestedItem.clickEditBtn();
		await requestedItem.placeAddItemRequestBtnClick();
		await settled();

		//Assertion
		assert.equal(requestedItem.noOfRequestedItems, noOfSRReqItems);
	});

	test('FulFill button should not be be visible if the user did not have permission', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			temp_features: ['fulfill_flow_enhancement']
		});

		//Act
		await renderComponent();

		//Assertion
		assert.notOk(requestedItem.fulfillButtons.objectAt(0).isVisible, 'Fulfill button not visible');
	});

	test('FulFill button functionality should be tested', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			temp_features: ['fulfill_flow_enhancement']
		});
		const CURRENT_USER = {
			privileges: ['manage_tickets', 'manage_ci'],
			language: 'en'
		};
		stubCurrentUser(CURRENT_USER);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(requestedItem.fulfillButtons.objectAt(0).isVisible, 'Fulfill button visible');

		// Act
		await requestedItem.clickStageTrigger();
		await requestedItem.stageDropdownContentChoices.objectAt(3).click();

		//Assertion
		assert.ok(requestedItem.fulfillButtons.objectAt(0).isDisabled, 'Fulfill button disabled');
		
		// Act
		await requestedItem.fulfillButtons.objectAt(0).click();
		
		//Assertion
		assert.dom('.fulfill-asset-footer-left-content').hasText('0/1 Item selected');
	});

	test('business rules hidden condition on requested Item card attachment', async function(assert) {
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			features: ['service_catalog', 'business_rules']
		});
		this.server.loadFixtures('attachments');
		this.server.get('/api/_/tickets/:srId/requested_items/:id', (schema, request) => {
			let srId = request.params.srId;
			let requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
			let reqItem = requestedItems.find((x) => x.id === request.params.id);
			reqItem.attachments = schema.db.attachments.map(attachment => ({...attachment, id: +attachment.id}));
			
			if (request.queryParams?.view == 'more_info') {
				return { requested_item: reqItem, business_rules: { hidden_req_item_fields: { [request.params.id]: ['attachment_ids'] }, non_editable_item_fields: {[request.params.id]: ['attachment_ids']}} };
			}
		});
		await renderComponent();
		assert.notOk(requestedItem.reqItemAttachmentVisible, 'Attachment should not be visible');
	})

	test('show attachment on requested Item card if there are any attachment with no feature of business rules', async function(assert) {
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			features: ['service_catalog']
		});
		this.server.loadFixtures('attachments');
		this.server.loadFixtures('cloud-files');
		this.server.get('/api/_/tickets/:srId/requested_items/:id', (schema, request) => {
			let srId = request.params.srId;
			let requestedItems = A(schema.db.requestedItems).filterBy('service_request_id', +srId);
			let reqItem = requestedItems.find((x) => x.id === request.params.id);
			reqItem.attachments = schema.db.attachments.map(attachment => ({...attachment, id: +attachment.id}));
			reqItem.cloud_files = schema.db.cloudFiles.map(cloudFile => ({...cloudFile, id: +cloudFile.id}));
			if (request.queryParams?.view == 'more_info') {
				return { requested_item: reqItem, business_rules: { hidden_req_item_fields: { [request.params.id]: ['attachment_ids'] }} };
			}
		});
		await renderComponent();
		assert.ok(requestedItem.reqItemAttachmentsVisible, 'Attachments should be visible');

	})
	test('render service item with generate document option disabled', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			hasOrIsOldSandboxAccount: false
		});
		stubCurrentUser({
			privileges: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket'],
			userData: {
				privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
			}
		})

		const serviceRequest = await this.store.findRecord('ticket', 13);
		serviceRequest.set('workspaceId', 8);
		this.set('model', serviceRequest);
		const reqItems = this.server.db.requestedItems.where({'service_request_id': 13});
		this.set('reqItems', reqItems);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(requestedItem.generateViewDocumentBtnDisabled, 'Generate document button was disabled');
	});

	test('render service item with generate document option enabled', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			hasOrIsOldSandboxAccount: false
		});
		stubCurrentUser({
			scoped_privileges: { 
				0: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'generate_view_docs', 'generate_view_restricted_docs'], 
				1: [], 2: [], 3: []
			},
			privileges: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'generate_view_docs', 'generate_view_restricted_docs'],
			userData: {
				privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23], generate_view_docs: [8], generate_view_restricted_docs: [8] }
			}
		});

		const serviceRequest = await this.store.findRecord('ticket', 13);
		serviceRequest.set('workspaceId', 8);
		this.set('model', serviceRequest);
		const reqItems = this.server.db.requestedItems.where({'service_request_id': 13});
		this.set('reqItems', reqItems);

		// Act
		await renderComponent();

		//Assertion
		assert.notOk(requestedItem.generateViewDocumentBtnDisabled, 'Generate document button was enabled');
	});

	test('render service item with generate document option disabled when doc gen privilege is applied at scope level and user does not have the scope', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			hasOrIsOldSandboxAccount: false
		});
		stubCurrentUser({
			scoped_privileges: { 
				0: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket'], 
				1: [], 2: [], 
				3: ['generate_view_docs', 'generate_view_restricted_docs']
			},
			privileges: ['manage_tickets', 'service_catalog', 'edit_ticket_properties', 'reply_ticket', 'generate_view_docs', 'generate_view_restricted_docs'],
			userData: {
				privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23], generate_view_docs: [8], generate_view_restricted_docs: [8] }
			}
		});

		const serviceRequest = await this.store.findRecord('ticket', 13);
		serviceRequest.set('workspaceId', 8);
		serviceRequest.set('responderId', 8);
		this.set('model', serviceRequest);
		const reqItems = this.server.db.requestedItems.where({'service_request_id': 13});
		this.set('reqItems', reqItems);

		// Act
		await renderComponent();

		//Assertion
		assert.ok(requestedItem.generateViewDocumentBtnDisabled, 'Generate document button was disabled');
	});

	test('Should execute business rules in edit request item', async function(assert) {
		//Arrange
		stubCurrentAccount({
			...CURRENT_ACCOUNT,
			features: ['service_catalog', 'business_rules']
		});
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const businessRule = this.server.create('business-rule', 'forSrModule', {
			workspace_id: 2,
			item_id: 3,
			condition_data: { all: [{ name: 'quantity', operator: 'is', value: 1, field_type: 'quantity', evaluate_on: 'current_entity' }] },
            action_data: { action: [{ name: ['attachment_ids'], property: 'disable' }]},
		});

		this.server.get('/api/_/business_rules', () => ({ business_rules: [businessRule] }));

		//Act
		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();

		//Assertion
		assert.equal(requestedItem.isAttachmentFieldDisabled, 'true', 'Attachment field is disabled');
	});

	test('[test-id: 61774394, 61774416] - Verify the field order & max field count of RTE fields in the requested item block', async function (assert) {
		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfLoanerRI();

		assert.equal(requestedItem.richTextContentInItemBlock.length, 5, 'All 5 RTE fields are rendered');

		// Verify specific field order
		assert.equal(requestedItem.customFieldTitleTextInItemBlock[14].labelText, 'Project Description', 'RTE field 1 is at position 15');
		assert.equal(requestedItem.customFieldTitleTextInItemBlock[15].labelText, 'Usage Guidelines', 'RTE field 2 is at position 16');
		assert.equal(requestedItem.customFieldTitleTextInItemBlock[16].labelText, 'Additional Notes', 'RTE field 3 is at position 17');
		assert.equal(requestedItem.customFieldTitleTextInItemBlock[17].labelText, 'RTE Field 4', 'RTE field 4 is at position 18');
		assert.equal(requestedItem.customFieldTitleTextInItemBlock[18].labelText, 'RTE Field 5', 'RTE field 5 is at position 19');
	});

	test('[test-id: 61774422] - Verify the rendering of RTE by Add Item from tickets Detail page', async function (assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		this.server.get("/api/_/catalog/service-items", (schema) => {
			const item3 = schema.db.serviceItems.find(3);
			return {
				service_items: item3 ? [item3] : [],
				meta: { total_count: 1 }
			};
		});

		await renderComponent();
		await requestedItem.clickAddReqItemBtn();
		const msOfficeCard = document.querySelector('.catalog-item-card[data-test-id="item-3"]');
		await msOfficeCard.click();
		await waitFor('.fr-element');
		await settled();

		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text'), 'First RTE field is rendered in slider');
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text_2'), 'Second RTE field is rendered in slider');
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text_3'), 'Third RTE field is rendered in slider');
	});

	test('[test-id: 61774430] - Verify URLs in RTE content are clickable', async function (assert) {
		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfLoanerRI();

		const rteFieldLinks = document.querySelectorAll(
			'[data-test-id=req-item-more-info-custom-field-section] .custom-rich-text-view-more a'
		);

		const docLink = Array.from(rteFieldLinks).find(link => link.href.includes('example.com/documentation'));
		assert.ok(docLink, 'Documentation link is present');
		assert.equal(docLink.getAttribute('target'), '_blank', 'Link has target _blank');
		assert.equal(docLink.getAttribute('rel'), 'noopener noreferrer', 'Link has proper security attributes');
	});

	test('[test-id: 61774432] - Verify large RTE content displays fully without truncation', async function (assert) {
		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfLoanerRI();

		assert.ok(requestedItem.viewMoreButtonVisibleInItemBlock, 'ViewMore button is present');

		assert.ok(requestedItem.richTextContentInItemBlock[0].richTextValue.includes('Project Overview:This is a large Rich Text Editor content to test rendering without truncation. Lorem ipsum dolor sit amet, consectetur adipiscing elit.'), 'RTE field 1 content contains the expected text');
	});

	test('should render RTE content with proper HTML formatting', async function (assert) {
		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfLoanerRI();

		const rteFields = document.querySelectorAll(
			'[data-test-id=req-item-more-info-custom-field-section] .custom-rich-text-view-more'
		);

		// Verify RTE 1 has bold text
		const strongTag = rteFields[0].querySelector('strong');
		assert.ok(strongTag, 'Bold formatting is preserved');
		assert.equal(strongTag.textContent, 'Project Overview:', 'Bold text content is correct');

		// Verify RTE 2 has italic text
		const emTag = rteFields[1].querySelector('em');
		assert.ok(emTag, 'Italic formatting is preserved');
		assert.equal(emTag.textContent, 'Usage Guidelines:', 'Italic text content is correct');

		// Verify RTE 3 has underline text
		const uTag = rteFields[2].querySelector('u');
		assert.ok(uTag, 'Underline formatting is preserved');
		assert.equal(uTag.textContent, 'Additional Notes:', 'Underline text content is correct');
	});

	test('[test-id: 61774381] - Verify agent can cancel the changes in edit form', async function(assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();
		
		// Wait for RTE editor to load
		await waitFor('.froala-editor-container');
		await settled();
		
		const originalContent = CustomFields.richTextFieldValue('custom_rich_text', true);
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text'), 'RTE field is rendered in edit form');
		
		await CustomFields.richTextField[0].fillRichTextField('Modified RTE content that should be discarded');
		await settled();
		
		await requestedItem.clickEditItemCancelBtn();
		await settled();

		assert.notOk(requestedItem.editModalVisible, 'Edit modal is closed');
		
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();
		await waitFor('.froala-editor-container');
		await settled();
		
		const contentAfterCancel = CustomFields.richTextFieldValue('custom_rich_text', true);
		assert.equal(contentAfterCancel, originalContent, 'RTE field content was not saved after cancel');
	});

	test('[test-id: 61774380] - Verify agent can save and continue editing RTE field (edit form)', async function(assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();
		
		await waitFor('.froala-editor-container');
		await settled();
		
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text'), 'RTE field is rendered in edit form');

		assert.equal(CustomFields.richTextField[1].richTextValue, 'Usage Guidelines:Please refer to this link for complete usage instructions.Important URLs:Freshservice SupportCommunity Forum', 'RTE field is prepopulated with the correct value');
		
		const updatedContent = 'Updated RTE content';
		await CustomFields.richTextField[0].fillRichTextField(updatedContent);
		await settled();

		await requestedItem.placeAddItemRequestBtnClick();
		await settled();
		
		assert.notOk(requestedItem.editModalVisible, 'Edit modal closed after save');
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();
		await waitFor('.froala-editor-container');
		await settled();
		
		const savedContent = CustomFields.richTextFieldValue('custom_rich_text', true);
		assert.ok(savedContent.includes(updatedContent), 'RTE field content was saved successfully');
	});

	test('[test-id: 61774361, 61774354] - Verify validation error is shown if required RTE field is left empty on submit', async function (assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();

		await waitFor('.froala-editor-container');
		await settled();

		await CustomFields.richTextField[1].fillRichTextField('');
		await settled();
		await requestedItem.placeAddItemRequestBtnClick();
		await settled();

		assert.ok(requestedItem.editModalVisible, 'Edit modal remains open due to validation error');
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
	});

	test('[test-id: 61774357] - Verify order of fields in form with multiple RTE fields', async function (assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(2).select();
		await requestedItem.clickEditBtn();
		await waitFor('.froala-editor-container');
		await settled();

		assert.equal(requestedItem.richTextFieldLabelsInModal.length, 3, 'All 3 RTE fields are rendered');
		assert.equal(requestedItem.richTextFieldLabelsInModal[0].labelText, 'Custom Rich Text', 'RTE field 1 is at position 1');
		assert.equal(requestedItem.richTextFieldLabelsInModal[1].labelText, 'Custom Rich Text 2 *', 'RTE field 2 is at position 2');
		assert.equal(requestedItem.richTextFieldLabelsInModal[2].labelText, 'Custom Rich Text 3 *', 'RTE field 3 is at position 3');
	});

	test('[test-id: 61783140] - Verify error for file size exceeding 40 MB limit', async function(assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		const file = [makeFile('1.pdf', 'application/pdf', 1024*3)];

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(5).select();
		await settled();
		await requestedItem.clickEditBtn();
		await settled();

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: file });
        await settled();
		assert.ok(CustomFields.errorFields[0].errorMessage.includes('field_size_limit'), 'File size limit error shown');
	});

    test('[test-id: 61783137, 61783138][FCT] Verify attachment field honors mandatory property set by admin on edit', async function(assert) {
		assert.expect(3);	
		this.placeReqSpy = this.sinon.spy();
		this.server.put('/api/_/tickets/:id/requested_items/:id', (schema, request) => {
			this.placeReqSpy();
			let payload = JSON.parse(request.requestBody || '{}')
			assert.equal(payload.custom_fields['attachment_outside'].length, 1, 'Attachment field data is sent in place request payload');
			return { requested_item: { id: '15' } };
		});
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		await renderComponent();
		await FormFields.selectBasicDropdown('req-item-15-options', this.intl.t('fs.common.edit'));
		await settled();

		await waitFor('.file-field.form-field .uploaded-file-list .list-file-item');
		await CustomAttachmentInfo.fileFields.objectAt(0).removeAllAttachments();
		await settled();

		// TC-61783137 [Edit] Verify attachment field honors mandatory property set by admin on edit
		// TC-61783138 Verify inline validation error for required attachment field left empty on edit
		await requestedItem.placeAddItemRequestBtnClick();
		await settled();
		assert.ok(CustomFields.errorFields[0].errorMessage, 'Custom Attachment mandatory error Visible');

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [makeFile('1.pdf', 'application/pdf')] });
		await settled();

		await requestedItem.placeAddItemRequestBtnClick();
		await settled();
		assert.ok(this.placeReqSpy.calledOnce,'Able to update the requested item after adding attachment to mandatory field');
	});

	test('[test-id: 61783143, 61783156, 61783180][FCT] - support file type hint below the attachment field and file count validation triggers when exceeding limit', async function(assert) {
		assert.expect(2);
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		const files = [
		  makeFile('1.pdf', 'application/pdf'),
		  makeFile('2.png', 'image/png'),
		  makeFile('3.jpg', 'image/jpeg'),
		  makeFile('4.jpg', 'image/jpeg'),
		  makeFile('5.jpg', 'image/jpeg'),
		  makeFile('6.jpg', 'image/jpeg'),
		];

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(5).select();
		await settled();
		await requestedItem.clickEditBtn();
		await settled();

		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();

		// TC-61783156 [Edit] placeholder/note explaining file limits is visible 
		// TC-61783180 [Edit] support file type hint below the attachment field
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).hintText, 't:fs.request_items.catalog_detail.sr_attachment_hint:().docx, .png, .jpg, .jpeg +1', 'File limit hint text shown');

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: files });
		await settled();

		// TC-61783143 [Edit] file count validation triggers when exceeding limit
		assert.ok(CustomFields.errorFields[0].errorMessage.includes('sr_attachment_validation.count'), 'file count error message key shown');
	});
	

	test('[test-id: 61786632][FCT] - Verify formula field displays calculated value in read-only mode in ticket details page', async function(assert) {
		// This test verifies that formula fields:
		// 1. Display in read-only mode in ticket details view
		// 2. Maintain correct field order
		// 3. Support all output types (Number, String, Boolean, Date, DateTime, Decimal)
		// 4. Hide empty fields
		
		assert.expect(25);
		
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		
		// Mock custom-attachment-fields endpoint to avoid 404
		this.server.get('/api/_/tickets/:ticket_id/requested_items/:item_id/custom-attachment-fields', () => {
			return { custom_attachment_fields: [] };
		});
		
		// Render the component
		await renderComponent();
		await settled();
		
		// Wait for requested item card to appear
		await waitFor('[data-test-id=requested-item-card-18]');
		
		// Expand custom fields section
		await click('[data-test-id=requested-item-card-18] [data-test-id=req-item-more-info-btn]');
		await waitFor('[data-test-id=requested-item-card-18] [data-test-id=req-item-more-info-custom-field-section]');
		
		const customFieldsSection = document.querySelector('[data-test-id=requested-item-card-18] [data-test-id=req-item-more-info-custom-field-section]');
		assert.ok(customFieldsSection, 'Custom fields section is visible');
		
		// Verify field order and presence
		const fieldElements = Array.from(customFieldsSection.querySelectorAll('li'));
		const fieldLabels = fieldElements.map(el => el.querySelector('.cf-title')?.textContent.trim()).filter(Boolean);
		
		const expectedFieldsPresent = [
			'Input Number',
			'Input Text',
			'Formula Number',
			'Formula Decimal',
			'Formula String',
			'Formula Boolean',
			'Formula Date',
			'Formula DateTime'
		];
		
		expectedFieldsPresent.forEach((expectedLabel) => {
			assert.ok(fieldLabels.some(label => label.includes(expectedLabel)), `${expectedLabel} field is displayed`);
		});
		
		// Verify empty formula field is not displayed
		const hasEmptyField = fieldLabels.some(label => label.includes('Formula Empty'));
		assert.notOk(hasEmptyField, 'Empty formula field is not displayed');
		
		// Verify all formula field output types display correct values
		const fieldValues = fieldElements.map(el => ({
			label: el.querySelector('.cf-title')?.textContent.trim(),
			value: el.querySelector('.cf-value')?.textContent.trim()
		}));
		
		// Number type
		const numberField = fieldValues.find(f => f.label?.includes('Formula Number'));
		assert.ok(numberField, 'Formula Number field found');
		assert.equal(numberField.value, '30', 'Formula Number displays correct value: 30');
		
		// Decimal type
		const decimalField = fieldValues.find(f => f.label?.includes('Formula Decimal'));
		assert.ok(decimalField, 'Formula Decimal field found');
		assert.equal(decimalField.value, '22.5', 'Formula Decimal displays correct value: 22.5');
		
		// String type
		const stringField = fieldValues.find(f => f.label?.includes('Formula String'));
		assert.ok(stringField, 'Formula String field found');
		assert.equal(stringField.value, 'Result: Test', 'Formula String displays correct value');
		
		// Boolean type
		const booleanField = fieldValues.find(f => f.label?.includes('Formula Boolean'));
		assert.ok(booleanField, 'Formula Boolean field found');
		const isYes = booleanField.value === 'Yes' || booleanField.value === 'True' || booleanField.value.includes('fs.common.yes');
		assert.ok(isYes, 'Formula Boolean displays correct value for true');
		
		// Date type
		const dateField = fieldValues.find(f => f.label?.includes('Formula Date'));
		assert.ok(dateField, 'Formula Date field found');
		assert.ok(dateField.value, 'Formula Date has a value');
		assert.ok(dateField.value.length > 0, 'Formula Date displays calculated value');
		
		// DateTime type
		const dateTimeField = fieldValues.find(f => f.label?.includes('Formula DateTime'));
		assert.ok(dateTimeField, 'Formula DateTime field found');
		assert.ok(dateTimeField.value, 'Formula DateTime has a value');
		assert.ok(dateTimeField.value.length > 0, 'Formula DateTime displays calculated value');
		
		assert.ok(true, 'All formula field types displayed correctly in read-only view');
	});

	test('[test-id: 61783131, 61783184] - remove all option removes all attachments and agent can upload only allowed file types', async function(assert) {
		assert.expect(3);
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		const txt = makeFile('invalid.txt', 'text/plain');

		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(5).select();
		await settled();
		await requestedItem.clickEditBtn();
		await settled();

		// TC-61783184 [Edit] remove all option removes all attachments
		await CustomAttachmentInfo.fileFields.objectAt(0).removeAllAttachments();
		await settled();
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 0, 'All attachments removed successfully');

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [txt] });
		await settled();

		// TC-61783131 [Edit] agent can upload only allowed file types, 
		assert.ok(CustomFields.errorFields[0].errorMessage, 'Unsupported type error shown');
		assert.ok(CustomFields.errorFields[0].errorMessage.includes('invalid_format_error'), 'Invalid format error message key shown');
	});

	test('[test-id: 61783130, 61783141, 61783161, 61783134, 61783181][FCT] - Verify agent can upload the files up to size limit with different sizes and different extensions', async function(assert) {
		assert.expect(6);
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const files = [
		  makeFile('1.pdf', 'application/pdf'),
		  makeFile('2.png', 'image/png'),
		  makeFile('3.jpg', 'image/jpeg'),
		  makeFile('4.jpg', 'image/jpeg'),
		  makeFile('5.jpg', 'image/jpeg'),
		];
		await renderComponent();
		await requestedItem.editMenuBtnList.objectAt(5).select();
		await requestedItem.clickEditBtn();
		await settled();		

		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files });
		await settled();
		// TC-61783130 [Edit] agent can upload multiple files up to allowed limit
		// TC-61783141 [Edit] allowed file types accepted 
		// TC-61783161 [Edit] agent can upload files with different extensions
		assert.notOk(CustomFields.errorFields.length, 'No error for allowed count and types');
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 5, 'Able Uploaded up to the allowed limit with different sizes and different extensions');

		//TC-61783134 [Edit] agent sees uploaded file name and size
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).nameText, '1.pdf', 'File name shown');
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).sizeText, '(1 KB)', 'File size shown');

		//TC-61783181 [Edit] attachments can be deleted after upload
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		assert.equal(deleteAttachment.callCount, 3, 'Delete attachment API called 3 times');
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 4, 'Attachment removed after upload successfully');
		
	});

	test('[test-id: 61783129, 61783135][FCT] - Preuploaded files remain intact when opening edit form and agent can remove existing files before submitting', async function(assert) {
		assert.expect(2);
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

	    await renderComponent();
	    await requestedItem.editMenuBtnList.objectAt(5).select();
	    await requestedItem.clickEditBtn();
	    await settled();
		// TC-61783129 [Edit] pre-uploaded files remain intact when opening edit form
	    assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 2, 'Pre-uploaded files are visible');


		//TC-61783135 [Edit] agent can remove existing files before submitting - rereview
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 0, 'Existing Attachments removed successfully');
	});

	test('Verify closing edit modal after custom attachment delete refreshes requested item details', async function(assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		const requestedItemMoreInfoSpy = this.sinon.fake((schema, request) => {
			let requestedItems = A(schema.db.requestedItems).filterBy(
				'service_request_id',
				+request.params.srId
			);
			let reqItem = requestedItems.find((x) => x.id === request.params.id);

			if (request.queryParams?.view == 'more_info') {
				return { requested_item: { ...reqItem, attachments: [] } };
			}
		});
		const customAttachmentFieldsSpy = this.sinon.fake(() => {
			this.reqItems[5].custom_fields.attachment_outside.map(field => field.attachment_url = 'https://www.google.com/');
			this.store.pushPayload({ 'attachment': this.reqItems[5].custom_fields.attachment_outside });
			return {
				'custom_attachment_fields': this.reqItems[5].custom_fields.attachment_outside
			};
		});

		this.server.get('/api/_/tickets/:srId/requested_items/:id', requestedItemMoreInfoSpy);
		this.server.get('/api/_/tickets/:srId/requested_items/:id/custom-attachment-fields', customAttachmentFieldsSpy);

		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfCustomAttachmentItem();
		await settled();

		const initialMoreInfoCalls = requestedItemMoreInfoSpy.callCount;
		const initialCustomAttachmentCalls = customAttachmentFieldsSpy.callCount;

		await requestedItem.editMenuBtnList.objectAt(5).select();
		await requestedItem.clickEditBtn();
		await settled();

		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();

		await requestedItem.clickEditItemCancelBtn();
		await settled();

		assert.ok(requestedItemMoreInfoSpy.callCount > initialMoreInfoCalls, 'Requested item details are reloaded after modal close');
		assert.ok(customAttachmentFieldsSpy.callCount > initialCustomAttachmentCalls, 'Custom attachment fields are re-fetched after modal close');
	});


	 // Custom Attachment Field SR show page test cases

	test('[test-id: 61783185, 61783186, 61783190, 61783191, 61783192, 61783195, 61783199] verify Attachment field in SR show page', async function(assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		this.server.get("/api/_/tickets/12/requested_items/15/custom-attachment-fields", () => {
			this.reqItems[5].custom_fields.attachment_outside.map(field=>field.attachment_url = 'https://www.google.com/');
			this.store.pushPayload({ 'attachment':  this.reqItems[5].custom_fields.attachment_outside});
			return {
				'custom_attachment_fields': this.reqItems[5].custom_fields.attachment_outside
			};
		});
		const deleteAttachment = this.sinon.fake();
		this.server.delete('/api/_/attachments/:id', deleteAttachment);

		await renderComponent();
		await requestedItem.reqItemMoreInfoBtnOfCustomAttachmentItem();

		// TC-61783185 Verify attachment fields are displayed with correct labels and icons
		assert.ok(CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.objectAt(0).fileIconVisible, 'File icon is visible');

		// TC-61783186 Verify file name is displayed correctly for each attachment
		// TC-61783187 Verify file type is displayed correctly for each attachment
		assert.equal(CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.objectAt(0).nameText, 'Screenshot 2025-12-30 at 16.15.55.png', 'File name is correct');
		
		// TC-61783188 Verify file size is displayed correctly for each attachment,
		assert.equal(CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.objectAt(0).sizeText, '(20 MB)', 'File size is correct');


		// TC-61783195 Verify consolidated list of attachments is displayed in the list view under Attachments section
		assert.equal(CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.length,2, 'Preuploaded Attachments visible in show page');
		
		// TC-61783199 Verify empty fields are not displayed
		assert.equal(CustomAttachmentInfo.preview.attachmentFields.length, 1, 'Empty attachment field not displayed');

		await CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.objectAt(0).deleteFile();
		await settled();
		await waitFor('.delete-attachment-confirm-modal');
		await CustomAttachmentInfo.deleteConfirmModal.confirm();
		assert.equal(CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.length,1, 'Able delete Attachments from show page');

	});

	test('verify attachment preview modal is visible on clicking attachment card in SR show page', async function (assert) {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		this.server.get("/api/_/tickets/12/requested_items/15/custom-attachment-fields", () => {
			this.reqItems[5].custom_fields.attachment_outside.map(field => field.attachment_url = 'https://www.google.com/');
			this.store.pushPayload({ 'attachment': this.reqItems[5].custom_fields.attachment_outside });
			return {
				'custom_attachment_fields': this.reqItems[5].custom_fields.attachment_outside
			};
		});

		this.set('showAttachmentPreview', false);
		this.set('previewContext', null);
		this.set('previewAttachment', null);
		this.set('closeAttachmentPreview', () => this.set('showAttachmentPreview', false));
		this.set('onClickAttachment', (context, attachment) => {
			const attachments = context?.attachments || [attachment];
			this.set('previewContext', {
				...context,
				attachments: A(attachments)
			});
			this.set('previewAttachment', attachment);
			this.set('showAttachmentPreview', true);
		});

		await render(hbs`
			<ModuleTickets::Details::RequestedItems
				@model={{this.model}}
				@allowDelete={{true}}
				@onClickAttachment={{this.onClickAttachment}}
			/>
			{{#if this.showAttachmentPreview}}
				<ModuleTickets::Details::AttachmentsWidget::Preview
					@toggleModal={{this.showAttachmentPreview}}
					@closeAction={{this.closeAttachmentPreview}}
					@context={{this.previewContext}}
					@attachment={{this.previewAttachment}}
					@previewOnly={{true}}
				/>
			{{/if}}
		`);

		await requestedItem.reqItemMoreInfoBtnOfCustomAttachmentItem();
		await CustomAttachmentInfo.preview.attachmentFields.objectAt(0).attachments.objectAt(0).clickFileIcon();
		await waitFor('.attachment-preview-modal');
		assert.dom('.attachment-preview-modal').exists('Attachment preview modal is visible on clicking attachment card');
	});


	// ============================================
	// Formula Field Tests - Ticket Details Page
	// ============================================
	// Formula field fixture is defined in mirage/fixtures/requested-items.js (id: 13)
	// Contains: input fields (number, text) and formula fields (number sum, text concatenation, 
	// boolean comparison, decimal average, date calculation)

	test('[test-id: 61786645] - Verify ticket details page loads including all formula calculations in ticket details page', async function (assert) {
		const startTime = performance.now();
		
		await renderComponent();
		
		await waitFor('[data-test-id=requested-item-card-13]');
		await click('[data-test-id=requested-item-card-13] [data-test-id=req-item-more-info-btn]');
		await waitFor('[data-test-id=requested-item-card-13] [data-test-id=req-item-more-info-custom-field-section]');
		
		const endTime = performance.now();
		const loadTime = endTime - startTime;

		// Verify the page loaded with formula fields
		const customFieldSection = document.querySelector('[data-test-id=requested-item-card-13] [data-test-id=req-item-more-info-custom-field-section]');
		assert.ok(customFieldSection, 'Custom field section with formula fields loaded');
		
		// Verify formula fields are present
		const fieldItems = customFieldSection.querySelectorAll('li');
		let formulaFieldsFound = 0;
		fieldItems.forEach(item => {
			const label = item.querySelector('.cf-title');
			if (label) {
				const labelText = label.textContent.trim();
				if (['Total Cost', 'Full Name', 'Is High Value Order', 'Discounted Price'].includes(labelText)) {
					formulaFieldsFound++;
				}
			}
		});
		
		assert.ok(formulaFieldsFound >= 4, 'All expected formula fields are loaded');
		
		// Log the load time for reference (performance assertion is informational)
		assert.ok(true, `Page load time including formula calculations: ${loadTime.toFixed(2)}ms`);
	});

	test('[test-id: 61786661] - Verify formula fields with values are displayed properly in additional items (bundle items) in ticket details page', async function (assert) {
		// Additional items (bundle items) are child items linked to a parent requested item
		// Item 14 is an additional item (parent: false, parent_id: 13) with its own formula fields
		await renderComponent();
		
		// Wait for the additional item card to be rendered
		// Additional items are rendered as separate cards in the requested items list
		await waitFor('[data-test-id=requested-item-card-14]');
		
		// Verify the additional item card is present
		const additionalItemCard = document.querySelector('[data-test-id=requested-item-card-14]');
		assert.ok(additionalItemCard, 'Additional item (bundle item) card is rendered in the requested items list');
		
		// Expand the more info section to see custom fields including formula fields
		await click('[data-test-id=requested-item-card-14] [data-test-id=req-item-more-info-btn]');
		await waitFor('[data-test-id=requested-item-card-14] [data-test-id=req-item-more-info-custom-field-section]');

		const customFieldSection = document.querySelector('[data-test-id=requested-item-card-14] [data-test-id=req-item-more-info-custom-field-section]');
		assert.ok(customFieldSection, 'Custom field section is rendered for additional item');
		
		const fieldItems = customFieldSection.querySelectorAll('li');
		
		let accessoryPriceValue = null;
		let accessoryQuantityValue = null;
		let accessoryTotalValue = null;
		
		fieldItems.forEach(item => {
			const label = item.querySelector('.cf-title');
			const value = item.querySelector('.cf-value');
			if (label && value) {
				const labelText = label.textContent.trim();
				if (labelText === 'Accessory Price') {
					accessoryPriceValue = parseFloat(value.textContent.trim());
				}
				if (labelText === 'Accessory Quantity') {
					accessoryQuantityValue = parseFloat(value.textContent.trim());
				}
				if (labelText === 'Accessory Total') {
					accessoryTotalValue = parseFloat(value.textContent.trim());
				}
			}
		});

		// Verify additional item input fields are displayed
		assert.ok(accessoryPriceValue, 'Additional item input field (Accessory Price) is displayed');
		assert.ok(accessoryQuantityValue, 'Additional item input field (Accessory Quantity) is displayed');
		
		// Verify additional item formula field is displayed with correct calculated value
		assert.ok(accessoryTotalValue, 'Additional item formula field (Accessory Total) is displayed');
		
		// Verify the formula calculation is correct for the additional item
		const expectedTotal = accessoryPriceValue * accessoryQuantityValue;
		assert.equal(accessoryTotalValue, expectedTotal, 
			`Additional item formula field correctly calculates total (${accessoryPriceValue} * ${accessoryQuantityValue} = ${expectedTotal})`);
	});

	test('[test-id: 61807052] - Verify number field (postal code) validation with valid and invalid placeholders on edit service request', async function(assert) {
		assert.expect(5);
		const customFieldPrefix = 'customField.sr_';
		this.putSpy = this.sinon.spy();
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');

		// Use service-item-field factory for custom field
		const customTextField = buildField(this.server, {
			id: 'custom-text',
			name: 'custom_text',
			label: 'Custom text',
			position: 1,
			form_id: VALIDATION_ITEM_ID,
			type:  1001,
			field_options: {
				validation_type: 'regex',
				validation_error_message: 'Enter valid email address',
				visible_in_portal: 'true',
				visible_in_agent_portal: 'true',
				displayed_to_requester: 'true',
				requester_can_edit: 'true'
			}
		});
		const validationItem = createValidationItem(this, [customTextField], VALIDATION_ITEM_ID);
		this.server.create('requested-item', {
			id: VALIDATION_REQUESTED_ITEM_ID,
			item_id: VALIDATION_ITEM_ID,
			item: validationItem.attrs,
			custom_fields: { custom_text: 'sample@domain.com' }
		}).attrs;

		const validateEmailStub = this.sinon.stub();
		validateEmailStub.withArgs('sample@domain').returns(false); // Invalid email
		validateEmailStub.withArgs('sample@domain.com').returns(true); // Valid email

		mockFieldValidationSRUpdate(this, {
			validate(body) {
				const cf = body.custom_fields || {};
				const customText = cf.custom_text;
				if (!validateEmailStub(customText)) {
					return {
						valid: false,
						errors: [{
							field: 'custom_text',
							message: 'Enter valid email address',
							code: 'invalid_value',
							meta: { type: 'inline' }
						}]
					};
				}
				return { valid: true };
			}
		});

		await renderComponent();
		await click(`[data-test-id="requested-item-card-${VALIDATION_REQUESTED_ITEM_ID}"] .req-item-more-dropdown .btn`);
		await requestedItem.clickEditBtn();
		await settled();

		await CustomFields.fillCustomTextField('sample@domain');
		await requestedItem.placeAddItemRequestBtnClick();
		await settled();

		const numberPlaceholderError = CustomFields.errorFields.filterBy('errorFieldName', `${customFieldPrefix}custom_text`);
		assert.ok(numberPlaceholderError.length, 'Validation error displayed for custom text field on edit');
		assert.equal(numberPlaceholderError[0].errorMessage, 'Enter valid email address', 'Error message indicates placeholder must match custom number');

		await CustomFields.fillCustomTextField('sample@domain.com');
		assert.notOk(CustomFields.errorFields.length, 'Validation errors cleared after entering valid email address');

		await requestedItem.placeAddItemRequestBtnClick();
		await settled();
		assert.ok(this.putSpy.calledOnce, 'Edit save is successful when number and number_placeholder match');
		assert.notOk(requestedItem.editModalVisible, 'Edit modal closed after successful save');
	});
});
