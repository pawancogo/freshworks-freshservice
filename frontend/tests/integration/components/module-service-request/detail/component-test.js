import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled, waitUntil, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { waitFor } from '@ember/test-helpers';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { clickTrigger, typeInSearch, selectChoose } from 'ember-power-select/test-support/helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import CustomFields from 'freshservice/tests/pages/components/module-service-request/fields';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { setupFullCalendar } from 'freshservice/tests/lib/test-helpers/full-calendar';

import SERVICE_ITEMS from "freshservice/mirage/fixtures/service-items";

const ReqInfo = CatalogDetail.reqInfo;
const CustomAttachmentInfo = CustomFields.customAttachmentInfo;

const ITEMS = {
	ALL_VISIBLE_ITEM     : 10,
	ALL_HIDDEN_ITEM      : 30,
	LOANER_ITEM          : 87,
	LOANER_ITEM_NO_LOC	 : 88,
	ALL_FIELDS           : 153,
	SEC_FIELDS           : 147,
	PARENT_FIELD         : 117,
	NESTED_FIELD         : 128,
	TWO_LVL_NESTED_FIELD : 129,
	ATTACHMENT_MANDATE   : 19,
	SECTION_POSITION		 : 6,
	AGENT_HIDDEN_FIELDS  : 19,
	PRE_POPULATE_ITEM    : 3,
	CUSTOM_ATTACHMENT_ITEM  : 31,
	DERIVED_ATTACHMENT_HINT_ITEM : 316,
	BUNDLE_ITEM          : 345,
	NO_CUSTOM_FIELDS_ITEM   : 57,
	LARGE_PARENT_ITEM_ID    : 152,
	// Shared nested field collision test items (from real API payload)
	SHARED_NESTED_MAIN_ITEM      : 234,  // display_id: 142
	SHARED_NESTED_ADDITIONAL_ITEM: 233   // display_id: 141
}

const FILTERED_ITEMS = SERVICE_ITEMS.filter(item => Object.values(ITEMS).includes(item.id));

const TEST_USER = {
	userEmail: 'sample@freshservice.com'
}

const customFieldPrefix = 'customField.sr_';
function makeFile(name = 'file.bin', type = 'application/pdf', sizeBytes = 1024) {
  const blob = new Blob([new Uint8Array(sizeBytes)], { type });
  return new File([blob], name, { type });
}
const additionalItemCustomFieldPrefix = 'sr_';

module('Integration | Component | module-service-request/detail', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFullCalendar(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('service-items');
		this.server.loadFixtures('users');
		this.store.pushPayload({'service-items': FILTERED_ITEMS});

		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.location = {
			getURL: () => '',
			onUpdateURL : () => {}
		}
		this.router.setupRouter();
		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(async function() {
		await this.store.unloadAll();

		this.owner.destroy('service:store');
	});

	async function renderComponent(testInstance, itemId = ITEMS.ALL_VISIBLE_ITEM) {
		let model = testInstance.store.peekRecord('service-item', itemId)
		testInstance.set('model', model);

		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);
	}

	// 1.
	test('it should show default requester fields', async function(assert) {
		stubCurrentAccount({ temp_features: ['service_request_description'] });

		await renderComponent(this);

		assert.ok(ReqInfo.reqFieldVisible, 'Requester field visible');
		assert.notOk(ReqInfo.addCCVisible, 'Add Cc field should be hidden');
		assert.equal(ReqInfo.CcBtnText, this.intl.t('fs.form.add_cc'), 'Add Cc button text match');  // Should add translations?
		assert.ok(ReqInfo.reqForCheckboxVisible, 'Requester checkbox should be visible');
		assert.notOk(ReqInfo.reqForCheckboxChecked, 'Requester checkbox should be unchecked by default');
		assert.ok(CatalogDetail.ticketInfo.descriptionVisible, 'Description field visible');
	});

	// 2.
	test('it should show item content when loaded', async function(assert) {

		await renderComponent(this);

		assert.equal(CatalogDetail.itemInfo.title, 'Apple MacBook', 'Item name text match');
		assert.notEqual(CatalogDetail.qtyInfo.qtyTitle, '');
		assert.ok(CatalogDetail.reqInfo.reqFieldVisible);

	});

	// 3.
	test('it should show cost, delivery and quantity when loaded with visibility true', async function(assert) {

		await renderComponent(this);

		assert.ok(CatalogDetail.itemInfo.costVisible, 'Cost should be visible');
		assert.ok(CatalogDetail.itemInfo.deliveryVisible, 'Delivery time visible');
		assert.notEqual(CatalogDetail.qtyInfo.qtyTitle, '', 'Quantity title Visible');

	});

	// 4.
	test('it should hide cost, delivery and quantity when loaded with visibility false', async function(assert) {

		await renderComponent(this, ITEMS.ALL_HIDDEN_ITEM);

		assert.notOk(CatalogDetail.itemInfo.costVisible, 'Cost should be hidden');
		assert.notOk(CatalogDetail.itemInfo.deliveryVisible, 'Delivery time hidden');
		assert.equal(CatalogDetail.qtyInfo.qtyTitle, '', 'Quantity title hidden');

	});

	// 5.
	test('it should prefill the requester email as logged in user email', async function(assert) {
		await renderComponent(this);
		assert.ok(CatalogDetail.reqInfo.reqFieldValue.indexOf('sample@freshservice.com') >= 0, 'Email is prefilled');
	});

	// 6.
	test('it should validate requested for field', async function(assert) {
		await renderComponent(this);

		await CatalogDetail.reqInfo.clickReqForCheckbox();
		assert.ok(CatalogDetail.reqInfo.reqForFieldVisible);
		await CatalogDetail.placeReq();

		await waitFor('.form-field--errors');
		assert.ok(CatalogDetail.errors.reqForErrorVisible, 'Requested For Error Visible');
	});

	// 7.
	test('it should add and remove attachment', async function(assert) {
		await renderComponent(this);

		await CatalogDetail.addAttachment({ files: [new Blob(['fileName'])] });
		assert.ok(CatalogDetail.attachmentVisible, 'Attachment Visible');

		await CatalogDetail.removeAttachment.objectAt(0).deleteFile();
		assert.notOk(CatalogDetail.attachmentVisible, 'Attachment hidden');

	});

	// 8.
	test('it should disable the place request button on preview', async function(assert) {
		//Adding this temp feature here becasue this item has already custom lookup
		stubCurrentAccount({ temp_features: ['ticket_custom_lookup'] });
		let model = this.store.peekRecord('service-item', ITEMS.PARENT_FIELD);
		this.set('model', model);
		this.set('mockFunction', () => {});
		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@preview={{true}}
				@onCancel={{this.mockFunction}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

		await waitFor('[data-test-id="child-items-container"]');

		assert.notEqual(CatalogDetail.additionalItems.items.length, 0, 'Preview should show additional items');
		assert.ok(CatalogDetail.placeReqDisabled, 'Place Request is disabled');
	});

	// 9.
	skip('it should validate attachment', async function(assert) {
		await renderComponent(this, ITEMS.ATTACHMENT_MANDATE);

		// Place Request
		await CatalogDetail.placeReq();

		// Assert Validation message displayed below attachment
		assert.ok(CatalogDetail.errors.attachment, 'Attachment Validation Message is displayed');

		// Add attachment
		await CatalogDetail.addAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})] });
		assert.ok(CatalogDetail.attachmentVisible, 'Attachment Visible');

		// Message should Hide
		assert.notOk(CatalogDetail.errors.attachment, 'Attachment Validation Message is hidden');

		await CatalogDetail.removeAttachment.objectAt(0).deleteFile();
		assert.notOk(CatalogDetail.attachmentVisible, 'Attachment hidden');
	});

	//LOANER ITEM CASES
	// 10.
	test('it should show three additional loaner fields for a loaner item page', async function(assert) {
		//Arrange
		this.server.loadFixtures('loanerItemSlots');
		await renderComponent(this, ITEMS.LOANER_ITEM);

		assert.ok(CatalogDetail.loanerFields.locationFieldIsVisible, 'Location field visible');
		assert.ok(CatalogDetail.loanerFields.fromDateFieldIsVisible, 'From Date field visible');
		assert.ok(CatalogDetail.loanerFields.toDateFieldIsVisible, 'To Date field visible');

	});

	// 11.
	test('it should not render location field for item with assets with no location', async function(assert) {
		//Arrange
		this.server.loadFixtures('loanerItemSlots');
		await renderComponent(this, ITEMS.LOANER_ITEM_NO_LOC);

		assert.notOk(CatalogDetail.loanerFields.locationFieldIsVisible, 'Location field is not visible');
		assert.ok(CatalogDetail.loanerFields.fromDateFieldIsVisible, 'From Date field visible');
		assert.ok(CatalogDetail.loanerFields.toDateFieldIsVisible, 'To Date field visible');

	});

	// 12.
	test('it should show/select alternate available slot', async function(assert) {
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days");
		const fromDate = nextDay.format("YYYY-MM-DD");
		const fromDateArr = fromDate.split('-');
		const formattedFromDate = nextDay.format('ddd, DD MMM');
		//const formattedNextDate = nextDay.format('DD MMM, YYYY');
		const toDate = moment.moment(new Date()).add(2, "days").format("YYYY-MM-DD");//After 3 days
		const toDateArr = toDate.split('-');

		//Arrange
		await renderComponent(this, ITEMS.LOANER_ITEM);

		//Act
		// await FormFields.selectBasicDropdown("locationId", "Canada");
		await FormFields.calendarSelectAnySingleDate("fromDate", fromDateArr[1]-1, fromDateArr[0], fromDate);
		await FormFields.calendarSelectAnySingleDate("toDate", toDateArr[1]-1, toDateArr[0], toDate);

		assert.ok(CatalogDetail.loanerFields.alternateSlotBtnIsVisible, true);

		await FormFields.selectBasicDropdown("alternate-slots", formattedFromDate+"  1:30 AM - "+formattedFromDate+"  2:00 AM");

		// let fromDateField = await FormFields.getDataForField('fromDate', true);
		// let toDateField = await FormFields.getDataForField('toDate', true);

		//Assert
		assert.notOk(CatalogDetail.loanerFields.alternateSlotBtnIsVisible, true);

		//Todo : The following check fails in CI alone.
		//"fromDateField" gives a day before when run in CI. This did not get resolved even while setting currentuser's TZ.
		// Need to debug in calendare get while revisitng

		// assert.equal(fromDateField.selected[0], formattedNextDate);
		// assert.equal(fromDateField.selected[1], '01:30 AM');
		// assert.equal(toDateField.selected[0], formattedNextDate);
		// assert.equal(toDateField.selected[1], '02:00 AM');
	});

	// 13.
	test('it should render no slots available message', async function(assert) {
		//Arrange
		this.server.loadFixtures('loanerItemSlots');
		await renderComponent(this, ITEMS.LOANER_ITEM);

		let srFormService = this.owner.lookup("service:sr-form");
		srFormService.setLoanerFieldsValidationStat(false);
		srFormService.setAvailableSlots(this.server.db.loanerItemSlots[1]); //availability false case

		await settled();
		let expected_no_slot_msg = this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slots`, {'service_item': this.model.name});

		assert.notOk(CatalogDetail.loanerFields.alternateSlotBtnIsVisible, true);
		assert.equal(CatalogDetail.loanerFields.slotsStatusText, expected_no_slot_msg);

	});

	// 14.
	test('it should assign a temp asset id for chosing available slot', async function(assert) {
		//Arrange
		this.server.loadFixtures('loanerItemSlots');
		await renderComponent(this, ITEMS.LOANER_ITEM);

		let srFormService = this.owner.lookup("service:sr-form");
		let availableSlot = this.server.db.loanerItemSlots[2];
		srFormService.setLoanerFieldsValidationStat(false);
		srFormService.setAvailableSlots(availableSlot); //availability true with temp asset id case

		await settled();

		let srAvailedAsset = this.store.peekAll('service-request').filterBy('id', null).lastObject.availAsset;

		assert.equal(srAvailedAsset, availableSlot.temp_asset_id);
		assert.notOk(CatalogDetail.loanerFields.alternateSlotBtnIsVisible, true);
		assert.notOk(CatalogDetail.loanerFields.slotsStatusIsVisible, true);

	});

	// 15.
	test('it should throw no slot available message for invalid date options', async function(assert) {

		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days");
		const fromDate = nextDay.format("YYYY-MM-DD");
		const fromDateArr = fromDate.split('-');
		const toDate = moment.moment(new Date()).add(2, "days").format("YYYY-MM-DD");//After 3 days
		const toDateArr = toDate.split('-');

		//Arrange
		await renderComponent(this, ITEMS.LOANER_ITEM);

		//Act
		await FormFields.calendarSelectAnySingleDate("fromDate", fromDateArr[1]-1, fromDateArr[0], fromDate);
		await FormFields.calendarSelectAnySingleDate("toDate", toDateArr[1]-1, toDateArr[0], toDate);

		await settled();

		const fourDaysLater = moment.moment(new Date()).add(4, "days");
		const changedFromDate = fourDaysLater.format("YYYY-MM-DD");
		const changedFromDateArr = changedFromDate.split('-');

		await FormFields.calendarSelectAnySingleDate("fromDate", changedFromDateArr[1]-1, changedFromDateArr[0], changedFromDate);

		await settled();

		let expected_no_slot_msg = this.intl.t(`fs.request_items.catalog_detail.loaner_sr.no_slot_for_requested_time`, {'service_item': this.model.name});

		assert.notOk(CatalogDetail.loanerFields.alternateSlotBtnIsVisible, true);
		assert.equal(CatalogDetail.loanerFields.slotsStatusText, expected_no_slot_msg);

	});
	///End of loaner test cases

	// 16.
	test('it should render all the basic custom fields', async function(assert) {
		const field_names = ['prefix', 'pronoun', 'name', 'bio', 'terms', 'decimal', 'age', 'detectives', 'choose_friends', 'today', 'now', 'cat', 'net_worth', 'link', 'agents', 'users', 'assets', 'departs'];
		await renderComponent(this, ITEMS.ALL_FIELDS);

		await waitFor('.custom-fields');
		field_names.forEach(field => assert.ok(CustomFields.isFieldVisible(field), `${field} is Visible`));
	});

	// 17.
	// TODO: Move to acceptance test once ticket details page issues are fixed
	skip('it should save all basic field values', async function(assert) {

		const moment = this.owner.lookup('service:moment');
		const day = moment.moment(new Date()).add(1, "days");
		const nextDay = day.format('YYYY-MM-DD');
		// const nextDayFromServer = day.locale('en').toISOString();

		let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);
		await renderComponent(this, ITEMS.ALL_FIELDS);

		await waitFor('.custom-fields');
		await CustomFields.fillPrefixField('Ms.');
		await FormFields.selectSingle(`${customFieldPrefix}pronoun`, 1);
		await CustomFields.fillNameField('Hermoine Granger');
		await CustomFields.fillBioField('Minister of Magic.\nHonorable member of Gryffindor house.');
		await CustomFields.toggleTermsField();
		await CustomFields.fillDecimalField('349.99');
		await CustomFields.fillAgeField('40');
		await FormFields.selectSingle(`${customFieldPrefix}detectives`, 0);
		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose_friends`, 0);
		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}choose_friends`, 1);
		await FormFields.calendarSelectSingleDate(`${customFieldPrefix}today`, nextDay);
		await FormFields.calendarSelectSingleDate(`${customFieldPrefix}now`, nextDay);
		await FormFields.selectSingle(`${customFieldPrefix}cat`, 0);
		await FormFields.selectSingle(`${customFieldPrefix}cd_04_sub`, 0);
		await FormFields.selectSingle(`${customFieldPrefix}cd_03_last`, 1);
		await CustomFields.fillProfileLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');

		await FormFields.autocompleteSelectMultiple(`${customFieldPrefix}agents`, 'test', 0);
		await FormFields.autocompleteSelectMultiple(`${customFieldPrefix}users`, 'andrea', 0);
		await FormFields.autocompleteSelectMultiple(`${customFieldPrefix}requester`, 'jerry', 0);
		await FormFields.autocompleteSelectMultiple(`${customFieldPrefix}departs`, 'sales', 0);

		await CustomFields.placeReq();
    assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 18.
	test('it should render the dependent childs based on the parent field (section fields)', async function(assert) {
		await renderComponent(this, ITEMS.SECTION_POSITION);
		await waitFor('.custom-fields');

		assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
		assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Second Field is the paragraph field');

		await FormFields.selectSingle(`${customFieldPrefix}parent`, 0);

		assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
		assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}agree`, 'First Parent Option | Child Field for checkbox position as expected');
		assert.equal(CustomFields.customFields[2].fieldName, `${customFieldPrefix}first_name`, 'First Parent Option | Child Field for textfield position as expected');
		assert.equal(CustomFields.customFields[3].fieldName, `${customFieldPrefix}more_num`, 'First Parent Option | Child Field for number field position as expected');
		assert.equal(CustomFields.customFields[4].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');

		await FormFields.selectSingle(`${customFieldPrefix}parent`, 1);

		assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
		assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}more_num`, 'Second Parent Option | Child Field for number field position as expected');
		assert.equal(CustomFields.customFields[2].fieldName, `${customFieldPrefix}agree`, 'Second Parent Option | Child Field for checkbox position as expected');
		assert.equal(CustomFields.customFields[3].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');

		await FormFields.selectSingle(`${customFieldPrefix}parent`, 2);

		assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
		assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');
	});

	// 19.
	test('it should render the dynamic childs fields in the expected position (section fields)', async function(assert) {
		await renderComponent(this, ITEMS.SEC_FIELDS);
		await waitFor('.custom-fields');

		assert.ok(CustomFields.isDynamicParentVisible, 'Parent Field Visible');
		assert.notOk(CustomFields.isChild1Visible, 'Child 1 field should be hidden');
		assert.notOk(CustomFields.isChild2MandatoryVisible, 'Child 2 Mandatory field should be hidden');
		assert.notOk(CustomFields.isChild2DeptVisible, 'Child 2 Dept Field should be hidden');

		await FormFields.selectSingle(`${customFieldPrefix}dynamic_parent`, 0);
		assert.ok(CustomFields.isChild1Visible, 'Child 1 field should be visible');
		assert.notOk(CustomFields.isChild2MandatoryVisible, 'Child 2 Mandatory field should be hidden');
		assert.notOk(CustomFields.isChild2DeptVisible, 'Child 2 Dept Field should be hidden');


		await FormFields.selectSingle(`${customFieldPrefix}dynamic_parent`, 1);
		assert.notOk(CustomFields.isChild1Visible, 'Child 1 field should be hidden');
		assert.ok(CustomFields.isChild2MandatoryVisible, 'Child 2 Mandatory field should be visible');
		assert.ok(CustomFields.isChild2DeptVisible, 'Child 2 Dept Field should be visible');

	});

	// 20.
	test('it should validate mandatory custom fields', async function(assert) {
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.ALL_FIELDS);
		await waitFor('.custom-fields');
		await CustomFields.placeReq();

		assert.equal(CustomFields.errorFields.length, 6, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}name`, 'Name field should throw manadatory validation error');
		assert.equal(document.activeElement.getAttribute('name'), `service-request[${customFieldPrefix}name]`, 'focus should move to the first invalid field');
		assert.equal(CustomFields.errorFields[0].errorMessage, "This field can't be blank");

		await CustomFields.fillNameField('Ron Weasley');
		await CustomFields.placeReq();

		assert.equal(document.activeElement.getAttribute('name'), `service-request[${customFieldPrefix}decimal]`);

		await CustomFields.fillDecimalField('349.99');
		await CustomFields.fillAgeField('40');
		await CustomFields.fillProfileLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
		await CatalogDetail.addAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})] });
		await settled();
		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 21.
	skip('it should validate custom fields format', async function(assert) {
		const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

		let longWord = '';
		for(let i=0; i<5; i++) {
			longWord += letters;
		}

		let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);
		await renderComponent(this, ITEMS.ALL_FIELDS);

		await waitFor('.custom-fields');
		await CustomFields.fillNameField(longWord);
		await CustomFields.placeReq();

		// Length validation
		assert.equal(CustomFields.errorFields.length, 6, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}name`, 'Name field should throw length validation error');
		assert.equal(CustomFields.errorFields[0].errorMessage, "This field is too long (maximum is 255 characters)");

		await CustomFields.fillNameField('Ron Weasley');

		// Decimal field validation
		await CustomFields.fillDecimalField('123456789.99');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}decimal`, 'Decimal field should throw format validation error');
		assert.equal(CustomFields.errorFields[0].errorMessage, 'This field is invalid');
		await CustomFields.fillDecimalField('2rand1.20');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}decimal`, 'Decimal field should throw format validation error');
		await CustomFields.fillDecimalField('12345678.99');
		await CustomFields.placeReq();
		assert.notEqual(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}decimal`, 'Decimal field should not throw format validation error');
		await CustomFields.fillDecimalField('1234.999');
		await CatalogDetail.addAttachment({ files: [new File(['MandatoryUrl'], 'MandatoryUrl.txt', {
			type: 'text/plain'
		})] });
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}decimal`, 'Decimal field should throw format validation error');

		await CustomFields.fillDecimalField('12.99');

		// Number field
		await CustomFields.fillAgeField('is just anumber');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}age`, 'Number field should throw format validation error');
		assert.equal(CustomFields.errorFields[0].errorMessage, 'This field is invalid', 'number field validation message match');
		await CustomFields.fillAgeField('30');

		// URL Field
		await CustomFields.fillProfileLinkField('random link text');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}profile_link`, 'Link field should throw format validation error');

		await CustomFields.fillProfileLinkField('https://en.wikipedia.org/wiki/Hermione_Granger');
		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 22.
	test('it should render location field as autocomplete with default choices', async function(assert) {
		await renderComponent(this, ITEMS.SEC_FIELDS);
		await waitFor('.custom-fields');

		assert.ok(CustomFields.isLocationFieldVisible, 'Location field is visible as autocomplete with default choices');

		await FormFields.autocompleteSelectMultipleWithoutSearch(`${customFieldPrefix}location_lookup`, 0);

		let selectedLocation = await FormFields.getDataForField(`${customFieldPrefix}location_lookup`, true);

		assert.equal(selectedLocation.selected, 'America', 'location selected field match');

	});

	// 23.
	test('it should render nested field as expected', async function(assert) {
		let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.NESTED_FIELD);
		await waitFor('.custom-fields');

		await FormFields.selectSingle(`${customFieldPrefix}country`, 0);
		await FormFields.selectSingle(`${customFieldPrefix}cd_02_state`, 0);
		await FormFields.selectSingle(`${customFieldPrefix}cd_01_city`, 0);

		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 24.
	test('it should validate nested field based on the choices', async function (assert) {
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.NESTED_FIELD);
		await waitFor('.custom-fields');

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}country`, 'Nested Parent (Country) should throw error');

		await FormFields.selectSingle(`${customFieldPrefix}country`, 0);
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}cd_02_state`, 'Nested Second level parent - state field should throw error');

		await FormFields.selectSingle(`${customFieldPrefix}cd_02_state`, 0);
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}cd_01_city`, 'Nested third level - city field should throw error');

		await FormFields.selectSingle(`${customFieldPrefix}country`, 1);
		await FormFields.selectSingle(`${customFieldPrefix}cd_02_state`, 0);
		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 25.
	test('it should render only two level nested field as expected', async function (assert) {
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.TWO_LVL_NESTED_FIELD);
		await waitFor('.custom-fields');

		await FormFields.selectSingle(`${customFieldPrefix}state`, 0);

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields[0].errorFieldName, `${customFieldPrefix}cd_01_city`, 'Nested Second level (last level) - city field should throw error');

		await FormFields.selectSingle(`${customFieldPrefix}cd_01_city`, 0);
		await CustomFields.placeReq();

		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	// 26.
	test('it should not render hidden custom fields', async function (assert) {

		await renderComponent(this, ITEMS.AGENT_HIDDEN_FIELDS);
		await waitFor('.custom-fields');

		assert.equal(CustomFields.contentFieldText, '', 'The content field should be hidden for agents');
	});

	// --------- New Requester email addition cases ---------
	// 27.
	test('it should show validate accepted email / name formats for requester fields', async function(assert) {
		let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this);

		await CatalogDetail.reqInfo.clickReqField()
		await CatalogDetail.reqInfo.fillReqField('newemailgoogle.com');

		await CustomFields.placeReq();

		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'email', 'requester email field should throw email validation error');

		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('newemail@google.com');

		await CatalogDetail.reqInfo.clickReqForCheckbox();
		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('reqforgoogle.com');

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'requestedFor', 'requester for email field should throw email validation error');

		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('reqfor@google.com');

		await CatalogDetail.reqInfo.clickBtnAddCC();
		await CatalogDetail.reqInfo.fillAddCC('randomdfsdfs.com');

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'ccEmails', 'cc emails field should throw email validation error');

		await CatalogDetail.reqInfo.clearAddCC();
		await CatalogDetail.reqInfo.fillAddCC('random@dfsdfs.com');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 0, 'No of error fields match');

		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');

	});

	// 28.
	test('it should show validate accepted email with name formats for requester fields', async function(assert) {
		let saveCallbackSpy = sinon.spy();
    this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this);

		await CatalogDetail.reqInfo.clickReqField()
		await CatalogDetail.reqInfo.fillReqField('newemailgoogle.com');

		await CustomFields.placeReq();

		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'email', 'requester email field should throw email validation error');

		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('new email <newemail@google.com>');

		await CatalogDetail.reqInfo.clickReqForCheckbox();
		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('rew google <reqforgoogle.com>');

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'requestedFor', 'requester for email field should throw email validation error');

		await CatalogDetail.reqInfo.clickReqForField();
		await CatalogDetail.reqInfo.fillReqForField('reg googl <reqfor@google.com>');

		await CatalogDetail.reqInfo.clickBtnAddCC();
		await CatalogDetail.reqInfo.fillAddCC('randomdfsdfs.com');

		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'ccEmails', 'cc emails field should throw email validation error');

		await CatalogDetail.reqInfo.clearAddCC();
		await CatalogDetail.reqInfo.fillAddCC('random <random@dfsdfs.com>');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 0, 'No of error fields match');

		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');

	});

	test('Should pre-populate user data', async function (assert) {
		stubCurrentAccount({ temp_features: [] });

		await renderComponent(this, ITEMS.PRE_POPULATE_ITEM);
		await waitFor('.custom-fields');

		assert.equal(CustomFields.inputValue('custom_text', true), 'Aaron', 'Pre-populated user name field value match');

		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_section`, 0);
		await waitFor('.custom-fields');
		assert.equal(CustomFields.textAreaValue('section_para_1', true), '12h', 'Pre-populated user name field value match');

		assert.equal(CustomFields.richTextFieldValue('custom_rich_text', true), 'Aaron', 'Pre-populated user name in rich text field editor');
		// Clear and fill the email field to trigger formFieldUpdate
		await CatalogDetail.reqInfo.clickReqField();
		await CatalogDetail.reqInfo.fillReqField('newemail@google.com');
		await CatalogDetail.reqInfo.clickReqField();
		await settled();
		assert.notEqual(CustomFields.inputValue('custom_text', true), 'Aaron', 'Pre-populated values are cleared when requester field is cleared');
		assert.notEqual(CustomFields.richTextFieldValue('custom_rich_text', true), 'Aaron', 'Pre-populated user name are cleared in rich text field editor');
	});

	test('Should render rich text field with toolbar options as expected', async function (assert) {
		assert.expect(16);
		await renderComponent(this, ITEMS.PRE_POPULATE_ITEM);
		await waitFor('.custom-fields');

		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text'), 'Rich text field is visible');
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text_2'), 'Rich text field 2 is visible');
		assert.ok(CustomFields.isRichTextFieldVisible('custom_rich_text_3'), 'Rich text field 3 is visible');

		const richTextToolbarOptions = ['bold', 'strikeThrough', 'italic', 'underline',
			'formatOL', 'formatUL', 'insertLink', 'insertImage', 'paragraphFormat', 'fontFamily', 'textColor', 'backgroundColor', 'moreMisc'];

		for (const option of richTextToolbarOptions) {
			assert.ok(CustomFields.richTextField[0].isToolbarOptionVisible(option), `${option} toolbar option is visible`);
		}
	});

	test('Should validate inline error message for rich text fields - mandatory message for multiple RTE fields', async function (assert) {
		await renderComponent(this, ITEMS.PRE_POPULATE_ITEM);
		await waitFor('.custom-fields');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 2, 'No of error fields match');
		assert.equal(CustomFields.errorFields[0].errorFieldName, 'customField.sr_custom_rich_text_2', 'Rich text field 3 should throw error');
		assert.equal(CustomFields.errorFields[0].errorMessage, "This field can't be blank", 'Rich text field 3 should throw mandatory message');
		assert.equal(CustomFields.errorFields[1].errorFieldName, 'customField.sr_custom_rich_text_3', 'Rich text field 2 should throw error');
		assert.equal(CustomFields.errorFields[1].errorMessage, "This field can't be blank", 'Rich text field 2 should throw mandatory message');
		await CustomFields.richTextField[2].fillRichTextField('Hello, world1!');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 1, 'No of error fields match');
		await CustomFields.richTextField[1].fillRichTextField('Hello, world2!');
		await CustomFields.placeReq();
		assert.equal(CustomFields.errorFields.length, 0, 'No of error fields match');
	});

	test('Should able to raise the SR with mixed content in rich text field', async function (assert) {
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.PRE_POPULATE_ITEM);
		await waitFor('.custom-fields');
		// Fill rich text field with mixed content including table
		const mixedHtml = '<h2>Project Requirements</h2><p>Please review the following:</p><table><tr><td>Item 1</td><td>Description</td></tr></table><ul><li>Point 1</li><li>Point 2</li></ul>';
		await CustomFields.richTextField[0].fillRichTextField(mixedHtml);
		await CustomFields.richTextField[1].fillRichTextField('Guidelines text');
		await CustomFields.richTextField[2].fillRichTextField('Additional notes');

		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
	});

	test('Should validate RTE fields inside section fields - mandatory and optional RTE in sections', async function (assert) {
		let saveCallbackSpy = sinon.spy();
		this.set('onModelSaveCallback', saveCallbackSpy);

		await renderComponent(this, ITEMS.PRE_POPULATE_ITEM);
		await waitFor('.custom-fields');
		await FormFields.selectSingle(`${customFieldPrefix}custom_dropdown_section`, 0);
		await waitFor('.custom-fields');

		await CustomFields.placeReq();

		assert.equal(CustomFields.errorFields.length, 3, 'No of error fields match');
		const sectionRteError = CustomFields.errorFields.filter(field => field.errorFieldName === `${customFieldPrefix}section_rte_1`);
		assert.equal(sectionRteError[0].errorMessage, "This field can't be blank", 'Mandatory RTE validation message should match');

		await CustomFields.richTextField[3].fillRichTextField('<p>Section RTE content with <strong>formatting</strong></p>');

		await CustomFields.richTextField[1].fillRichTextField('Guidelines text');
		await CustomFields.richTextField[2].fillRichTextField('Additional notes');

		await CustomFields.placeReq();
		assert.ok(saveCallbackSpy.calledOnce, 'Service Request should be placed successfully');
	});

	/**
	 * ---------------------------------------------------------------
	 * >--- SUB-MODULE FOR GROUPING MSP SPECIFIC CASES ---<
	 * ---------------------------------------------------------------
	 */
	module('MSP_ENV specific cases - service request detail', function (hooks) {
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			// Load workspace fixtures for MSP tests
			this.server.loadFixtures('workspaces');
			await this.store.findAll('workspace');
			const applicableToWorkspaceIds = [11, 9]; // Use workspace IDs that exist in fixtures

			// Mock marketplace adapter
			this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
			this.marketplaceAdapter.isMarketplaceScriptInitialized = false;
			this.marketplaceAdapter.publishEvent = sinon.stub();

			// Mock srForm service
			this.srForm = this.owner.lookup('service:srForm');

			// Mirage API mocks for workspace search
			this.server.get('/api/_/catalog/service-items/:id/applicable-workspaces', (schema) => {
				return {
					applicable_workspace_ids: schema.workspaces.all().models.filter(workspace => applicableToWorkspaceIds.includes(+workspace.id))
				}
			});

			this.server.get('search/autocomplete/workspaces', (schema) => {
				return {
					results: schema.workspaces.all().models.filter(workspace => applicableToWorkspaceIds.includes(+workspace.id))
				}
			});

			this.server.get('/api/_/workspaces', (schema) => {
				return {
					workspaces: schema.workspaces.all().models.filter(workspace => applicableToWorkspaceIds.includes(+workspace.id))
				}
			});
		});

		test('MSP_ENV: renders client field when shouldRenderClientField is true', async function(assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.ALL_VISIBLE_ITEM);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@parentWorkspaceId={{null}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			// Verify client field is rendered using page object
			assert.ok(CatalogDetail.workspaceField.isVisible, 'Client field should be rendered in MSP mode');
			assert.equal(CatalogDetail.workspaceField.label.text, `${this.intl.t('fs.common.workspace')} *`, 'Client field label should be displayed');
			assert.equal(CatalogDetail.workspaceField.placeholder.text, `${this.intl.t('fs.common.placeholders.workspace')}`, 'Client field placeholder should be displayed');
		});

		test('MSP_ENV: does not render client field when shouldRenderClientField is false', async function(assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.ALL_VISIBLE_ITEM);
			this.set('model', model);

			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{false}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			// Verify client field is not rendered using page object
			assert.notOk(CatalogDetail.workspaceField.isVisible, 'Client field should not be rendered when shouldRenderClientField is false');
		});

		test('MSP_ENV: pre-populates workspace when workspaceId is provided', async function(assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.ALL_VISIBLE_ITEM);
			model.set('applicableToWorkspaceIds', [8, 9]);
			this.set('model', model);

			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@parentWorkspaceId={{11}}
						@onModelSaveCallback={{this.onModelSaveCallback}}
						@wormholeQtyTo="new-sr-sidebar"
						@wormholeBtnsTo="sr-btn-container" />
					<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			// Open dropdown and select a workspace
			await CatalogDetail.workspaceField.openDropdown();
			// search for a workspace
			await CatalogDetail.workspaceField.fillSearch('test');
			assert.ok(CatalogDetail.workspaceField.options.length, 'Workspace options should be available');

			// Select the first available workspace option
			await CatalogDetail.workspaceField.options.objectAt(0).click();

			// Verify workspace is pre-populated
			assert.ok(CatalogDetail.workspaceField.selectedItem.isVisible, 'Selected workspace should be visible');
		});

		test('MSP_ENV: displays validation errors when workspace is required but not selected', async function(assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.ALL_VISIBLE_ITEM);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			// Try to place request without selecting workspace
			await CatalogDetail.placeReq();

			// Verify validation error is displayed
			assert.ok(CatalogDetail.workspaceField.hasError, 'Validation error should be displayed for required workspace field');
			assert.ok(CatalogDetail.workspaceField.errorMessage.isVisible, 'Error message should be visible');
		});

		test('MSP_ENV: should be able to place request', async function (assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', 57);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			let saveCallbackSpy = sinon.spy();
			this.set('onModelSaveCallback', saveCallbackSpy);
			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			await waitFor('.custom-fields');
			// Open dropdown and select a workspace
			await CatalogDetail.workspaceField.openDropdown();
			// search for a workspace
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(0).click();
			await CatalogDetail.reqInfo.clickReqField()
			await CatalogDetail.reqInfo.fillReqField('jerry@example.com');

			await CustomFields.placeReq();
			assert.ok(saveCallbackSpy.calledOnce, 'Service Request Placed');
		});

		test('MSP_ENV: should not render workspace field when service create form is opened from ticket details', async function (assert) {
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.ALL_VISIBLE_ITEM);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{false}}
					@parentWorkspaceId={{11}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			await waitFor('.custom-fields');
			assert.notOk(CatalogDetail.workspaceField.isVisible, 'Workspace field should not be rendered when shouldRenderClientField is false');
		});

		test('MSP_ENV: should render additional items only when workspace is selected', async function (assert) {
			stubCurrentAccount({
				temp_features: [],
				msp: true,
				isMultiWorkspaceMode: true
			});

			let model = this.store.peekRecord('service-item', ITEMS.BUNDLE_ITEM);
			model.set('applicableToWorkspaceIds', [1]);
			this.set('model', model);

			await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@shouldRenderClientField={{true}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

			// First, we need to select the child item (checkbox) and expand it to access its fields
			assert.notOk(CatalogDetail.additionalItems.sectionVisible, 'Additional items section should not be visible');

			// Select a workspace first
			await CatalogDetail.workspaceField.openDropdown();
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(0).click();
			await settled();

			assert.ok(CatalogDetail.additionalItems.sectionVisible, 'Additional items section should be visible after workspace selection');
		});

		test('MSP_ENV: it should throw error message if the mandatory child items is missing', async function (assert) {
			const warningFlashSpy = spyFlashMessage('warning');
			stubCurrentAccount({ temp_features: [] });

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', ITEMS.LARGE_PARENT_ITEM_ID);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			let saveCallbackSpy = sinon.spy();
			this.set('onModelSaveCallback', saveCallbackSpy);
			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			await waitFor('.custom-fields');
			// Open dropdown and select a workspace
			await CatalogDetail.workspaceField.openDropdown();
			// search for a workspace
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(0).click();
			await CatalogDetail.reqInfo.clickReqField()
			await CatalogDetail.reqInfo.fillReqField('jerry@example.com');

			await CustomFields.placeReq();
			assert.ok(warningFlashSpy.calledOnce, 'Mandatory error message is displayed');
		});

		test('MSP_ENV: it should render the dependent childs based on the parent field (section fields)', async function(assert) {
			let model = this.store.peekRecord('service-item', ITEMS.SECTION_POSITION);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			let saveCallbackSpy = sinon.spy();
			this.set('onModelSaveCallback', saveCallbackSpy);
			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@parentWorkspaceId={{11}}
					@shouldRenderClientField={{true}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);
			await waitFor('.custom-fields');
	
			assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
			assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Second Field is the paragraph field');
	
			await FormFields.selectSingle(`${customFieldPrefix}parent`, 0);
	
			assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
			assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}agree`, 'First Parent Option | Child Field for checkbox position as expected');
			assert.equal(CustomFields.customFields[2].fieldName, `${customFieldPrefix}first_name`, 'First Parent Option | Child Field for textfield position as expected');
			assert.equal(CustomFields.customFields[3].fieldName, `${customFieldPrefix}more_num`, 'First Parent Option | Child Field for number field position as expected');
			assert.equal(CustomFields.customFields[4].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');
	
			await FormFields.selectSingle(`${customFieldPrefix}parent`, 1);
	
			assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
			assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}more_num`, 'Second Parent Option | Child Field for number field position as expected');
			assert.equal(CustomFields.customFields[2].fieldName, `${customFieldPrefix}agree`, 'Second Parent Option | Child Field for checkbox position as expected');
			assert.equal(CustomFields.customFields[3].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');
	
			await FormFields.selectSingle(`${customFieldPrefix}parent`, 2);
	
			assert.equal(CustomFields.customFields[0].fieldName, `${customFieldPrefix}parent`, 'First Field is the Parent Section Dropdown');
			assert.equal(CustomFields.customFields[1].fieldName, `${customFieldPrefix}paragraph_outside_always`, 'Paragraph field outside section position as expected');
		});

		test('MSP_ENV: should render requested for field error', async function (assert) {
			stubCurrentAccount({ temp_features: [] });
			const errorFlash = spyFlashMessage('danger');

			// Set up the model for the test
			let model = this.store.peekRecord('service-item', 57);
			model.set('applicableToWorkspaceIds', [11, 9]);
			this.set('model', model);

			let saveCallbackSpy = sinon.spy();
			this.set('onModelSaveCallback', saveCallbackSpy);
			this.server.requestedForDomainMappedToAnotherClient = true;
			await render(hbs`
				<div id="new-sr-sidebar"></div>
				<ModuleServiceRequest::Detail
					@item={{this.model}}
					@shouldRenderClientField={{true}}
					@onModelSaveCallback={{this.onModelSaveCallback}}
					@wormholeQtyTo="new-sr-sidebar"
					@wormholeBtnsTo="sr-btn-container" />
				<section class="btn-container flex" id="sr-btn-container"></section>
			`);

			await waitFor('.custom-fields');
			// Open dropdown and select a workspace
			await CatalogDetail.workspaceField.openDropdown();
			// search for a workspace
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(0).click();
			await CatalogDetail.reqInfo.clickReqField()
			await CatalogDetail.reqInfo.fillReqField('jerry@example.com');

			await CustomFields.placeReq();
			assert.ok(errorFlash.calledOnce, 'Error flash message is shown');
		});

		test('MSP_ENV: location field autocomplete includes workspace_id in API calls when client filter changes', async function (assert) {
			stubCurrentAccount({
				temp_features: [],
				msp: true,
				isMultiWorkspaceMode: true
			});

			window.WorkspaceStrategiesUtils = {
				getsearchVisiblityStrategy: () => {
					return 2;
				}
			};
			// Track API calls for location autocomplete
			let locationApiCalls = [];

			// Mock the location autocomplete API
			this.server.get('/lookup_choices', (schema, request) => {
				const queryParams = request.queryParams;
				locationApiCalls.push({
					url: request.url,
					params: queryParams
				});

				return {
					results: [
						{ id: 1, name: 'New York Office', value: 'New York Office' },
						{ id: 2, name: 'London Office', value: 'London Office' }
					]
				};
			});

			let model = this.store.peekRecord('service-item', ITEMS.BUNDLE_ITEM);
			model.set('applicableToWorkspaceIds', [1]);
			// const childItemWithLocation = this.store.peekRecord('service-item', ITEMS.SEC_FIELDS);
			// model.set('childItems', [childItemWithLocation]);
			this.set('model', model);

			await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@shouldRenderClientField={{true}}
				@onModelSaveCallback={{this.onModelSaveCallback}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

			// Initially, no workspace is selected, so location field should be disabled
			assert.ok(CatalogDetail.workspaceField.isVisible, 'Workspace field should be visible');

			// Select a workspace first
			await CatalogDetail.workspaceField.openDropdown();
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(0).click();

			// Wait for the workspace selection to process
			await settled();

			// First, we need to select the child item (checkbox) and expand it
			assert.ok(CatalogDetail.additionalItems.items.length > 0, 'Child items should be available');

			// Select the child item checkbox to add it to the service request
			await CatalogDetail.additionalItems.items.objectAt(0).selectItem();

			// Toggle accordion to expand the child item form
			await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();

			// Verify the panel is expanded
			assert.ok(CatalogDetail.additionalItems.items.objectAt(0).panelVisible, 'Child item panel should be expanded');

			// Now we can interact with the location lookup field inside the expanded child item
			const locationFieldName = 'sr_location_lookup';
			const locationFieldSelector = `[data-test-field-name="${locationFieldName}"]`;
			await waitFor(locationFieldSelector);

			// Trigger autocomplete search (without selecting) to check API call
			await clickTrigger(locationFieldSelector);
			await typeInSearch(locationFieldSelector, 'office');
			await selectChoose(locationFieldSelector, '.ember-power-select-option', 0);
			await settled();

			// Verify that API calls include workspace_id parameter
			assert.ok(locationApiCalls.length, 'Location autocomplete API should have been called');
			assert.ok(FormFields.getPSDropdownSelectedTextByName(locationFieldName), 'Location field is selected');

			// change workspace should clear the location value and trigger new additional items
			await CatalogDetail.workspaceField.openDropdown();
			await CatalogDetail.workspaceField.fillSearch('test');
			await CatalogDetail.workspaceField.options.objectAt(1).click();
			await settled();

			await CatalogDetail.additionalItems.items.objectAt(0).selectItem();
			await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();
			assert.notOk(FormFields.getPSDropdownSelectedTextByName(locationFieldName), 'clears the previously selected location field value');
		});
	});

	test('[test-id: 61783074, 61783089] Verify required field validation for attachment', async function(assert) {
	  assert.expect(4);
	  const file = makeFile('sample.pdf', 'application/pdf');
	  this.placeReqSpy = sinon.spy();
	  this.server.post('/api/_/catalog/service-items/:id/place-request', (schema, request) => {
		this.placeReqSpy();
		let payload = JSON.parse(request.requestBody || '{}')
		assert.equal(payload.custom_fields['attachment_outside'].length, 1, 'Attachment field data is sent in place request payload');
		return { service_request: { id: 'sr-123' } };
      });
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

	  await CatalogDetail.placeReq();
	  await settled();
	  await waitFor('.form-field--errors');
	  assert.equal(CustomFields.errorFields[0].errorFieldName, 'customField.sr_attachment_outside', 'Custom Attachment field should throw error');
	  assert.equal(CustomFields.errorFields[0].errorMessage, "This field can't be blank", 'Custom Attachment field should throw mandatory message');
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [file] });
	  await settled();
	  await CatalogDetail.placeReq();
	  assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after uploading attachment');
	});

	test('[test-id: 61787473][FCT] Section fields: validations work for attachment fields in sections', async function(assert) {
	  assert.expect(5);

	  this.placeReqSpy = sinon.spy();
	  this.server.post('/api/_/catalog/service-items/:id/place-request', (schema, request) => {
		this.placeReqSpy();
		let payload = JSON.parse(request.requestBody || '{}')
		assert.equal(payload.custom_fields['aaaa'].length, 1, 'Section Attachment field data is sent in place request payload');
		return { service_request: { id: 'sr-123' } };
      });

	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
	  
	  const validFile = makeFile('section.pdf', 'application/pdf');
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [validFile] });		
	  await settled();

	  await CustomAttachmentInfo.selectSectionFromDD();
	  await FormFields.clickOnExactDropdownOption('First Choice');
	  assert.ok(CustomAttachmentInfo.fileFields.objectAt(1), 'Attachment field inside section visible');
	  
      await CatalogDetail.placeReq();
	  await waitFor('.form-field--errors');
	  assert.equal(CustomFields.errorFields[0].errorFieldName, 'customField.sr_aaaa', 'Custom Attachment mandatory error Visible for section  attachment field');
	  
	  
	  const inValidFile = makeFile('invalid.txt', 'text/plain');
	  await CustomAttachmentInfo.fileFields.objectAt(1).addAttachment({ files: [inValidFile] });
	  await settled();
	  assert.ok(CustomFields.errorFields[0].errorMessage.includes('sr_attachment_validation.invalid_format_error'), 'Unsupported type error shown for section attachment field');

	  await CustomAttachmentInfo.fileFields.objectAt(1).attachments.objectAt(0).deleteFile();
	  await settled();
	  await CustomAttachmentInfo.fileFields.objectAt(1).addAttachment({ files: [validFile] });
	  await settled();

	  await CatalogDetail.placeReq();
	  assert.ok(this.placeReqSpy.calledOnce, 'Able to place the request after uploading valid attachment in section field'); 
	});

	test('[test-id: 61783118][FCT] Verify the attachment fields working fine in bundle item request', async function(assert) {
	  assert.expect(2);	
	  await renderComponent(this, ITEMS.BUNDLE_ITEM);
	  const files = [
	    makeFile('1kb.pdf', 'application/pdf'),
	    makeFile('other.jpg', 'image/jpeg', 1030),
	  ];

		await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();
		await settled();
		assert.ok(CatalogDetail.additionalItems.items.objectAt(0).panelVisible, 'Child item panel should be expanded');

		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files });
		await settled();
		
		assert.equal(CustomFields.errorFields.length,0, 'Able to upload attachment in bundle item successfully');
	});

	test('Custom Attachment delete failed', async function (assert) {
		
		let failureToastrSpy = spyFlashMessage("danger");
		let file = makeFile('1.pdf', 'application/pdf');
		this.server.delete(`/api/_/attachments/1`, {}, 500);
		
		await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [file] });
	    await settled();
		await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
	    await settled();
		assert.ok(failureToastrSpy.calledOnce);
	});

	test('[test-id: 61783123][FCT] Verify Create request button is disabled until the file upload is complete', async function(assert) {
	  assert.expect(2);
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

	  const file = makeFile('slow.pdf', 'application/pdf');
	  CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [file] });
	  let placeReqButton = find('button[data-test-id="place-req"]');
	  
	  await waitUntil(() => CustomAttachmentInfo.fileFields.objectAt(0).attachments.length === 1);
	  assert.ok(placeReqButton.hasAttribute('disabled'), 'Place Request disabled during upload');

	  await settled();
	  assert.notOk(placeReqButton.hasAttribute('disabled'), 'Place Request enabled after upload completes');
	});

	test('[test-id: 61783067][FCT] Verify agent can remove the files while uploading', async function(assert) {
	  assert.expect(2);
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

	  const file = makeFile('slow.pdf', 'application/pdf');
	  CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [file] });
	  
	  let placeReqButton = find('button[data-test-id="place-req"]');
	  await waitUntil(() => CustomAttachmentInfo.fileFields.objectAt(0).attachments.length === 1);
	  assert.ok(placeReqButton.hasAttribute('disabled'), 'Place Request disabled during upload');
	  await settled();

	  await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
	  await settled();
	  assert.notOk(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 'Able to delete file while uploading');
	});

	test('verify retry custom attachment', async function(assert) {
	  this.server.post('/api/_/attachments', {}, 500);
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

	  const file = makeFile('slow.pdf', 'application/pdf');
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [file] });
	  await settled();
	  this.server.post('/api/_/attachments', (schema, request) => {
		let attachmentData = JSON.parse(request.requestBody);
		return schema.itilAttachments.create(attachmentData);
	  });

	  await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).retry.click();
	  await settled();
	  assert.notOk(CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).retry.visible, 'Attachment reuploaded successfully after retry');
	});

	test('[test-id: 61806397] Verify file upload to the attachment field fails and throws error toaster when global file setting is modified during the SR creation', async function (assert) {
		assert.expect(4);
		let dangerFlashSpy = spyFlashMessage('danger');
		this.server.post('/api/_/attachments', () => {
			return { errors: [{ code: 'invalid_value' }] };
		}, 400);

		await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
		await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [makeFile('invalid.pdf', 'application/pdf')] });
		await settled();

		// TC-61806397 Verify file upload to the attachment field fails and throws error toaster when global file setting is modified during the SR creation
		assert.ok(dangerFlashSpy.calledWith(this.intl.t('fs.form.attachfile.atachment_invalid_error')),
			'Invalid attachment error message is shown'
		);
		let invalidAttachment = CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0);
		assert.ok(invalidAttachment.deleteVisible, 'Remove icon is visible for invalid attachment');
		assert.ok(invalidAttachment.classNames.includes('security-error'), 'Invalid attachment row has security-error class');

		assert.notOk(find('button[data-test-id="place-req"]').hasAttribute('disabled'), 'Place Request button is enabled after invalid upload');
	});

	test('verify that files are automatically re-uploaded after deleting files once the upload limit is reached.', async function(assert) {
	  assert.expect(3);	
	  const files = [
        makeFile('1.pdf', 'application/pdf'),
        makeFile('2.png', 'image/png', 200),
        makeFile('3.jpg', 'image/jpeg', 300),
        makeFile('4.jpeg', 'image/jpeg', 400),
        makeFile('5.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 500),
		makeFile('6.jpeg', 'image/jpeg', 400),
	  ];
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: files });
	  await settled();
	  assert.ok(CustomFields.errorFields[0].errorMessage.includes('sr_attachment_validation.count'), 'Count exceed error shown');

	  await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
	  await settled();
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length,5, 'All attachments removed');
	  assert.notOk(CustomFields.errorFields.length, 'Count exceed error removed after deleting one file');
	  
	})

	test('[test-id: 61783069, 61783075, 61783091] Verify file type validation for unsupported file types', async function(assert) {			
	  const txt = makeFile('6.txt', 'text/plain');
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
	  
	  // TC-61783069 Verify agent can upload only allowed file types
	  // TC-61783075 Verify file type validation for unsupported file types
	  // TC-61783091 Verify file type validation for allowed file types
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [txt] });
	  await settled();
	  assert.ok(CustomFields.errorFields[0].errorMessage.includes('sr_attachment_validation.invalid_format_error'), 'Unsupported type error shown');
	  
	});

	test('[test-id: 61783076, 61783092, 61783126] Verify file count validation when exceeding limit and able to remove all attachments', async function(assert) {
	  assert.expect(2);	
	  const files = [
        makeFile('1.pdf', 'application/pdf'),
        makeFile('2.png', 'image/png', 200),
        makeFile('3.jpg', 'image/jpeg', 300),
        makeFile('4.jpeg', 'image/jpeg', 400),
        makeFile('5.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 500),
		makeFile('6.jpeg', 'image/jpeg', 400),
	  ];
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: files });
	  await settled();
	  // TC-61783076 Verify file count validation when exceeding limit
	  // TC-61783092 Verify file count validation for allowed file count
	  assert.ok(CustomFields.errorFields[0].errorMessage.includes('sr_attachment_validation.count'), 'Count exceed error shown');

	  // TC-61783126 Verify Remove all option should remove all attachments from a field
	  await CustomAttachmentInfo.fileFields.objectAt(0).removeAllAttachments();
	  await settled();
	  assert.notOk(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 'All attachments removed');
	  
	})

	test('[test-id: 61783122] Verify Support file type hint below the attachment field', async function(assert) {
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

	  // TC-61783122 Verify Support file type hint below the attachment field
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).hintText, 't:fs.request_items.catalog_detail.sr_attachment_hint:().docx, .png, .jpg, .jpeg +1', 'Support file type hint is shown below the attachment field');
	})

	test('[test-id: 61805619] Verify attachment-hint-text shows same file types as currentAccount attachment_extension_config and form field allowed_file_types (derived attachment field)', async function(assert) {
	  const extensions = ['.pdf', '.csv', '.docx', '.jpg', '.png'];
	  stubCurrentAccount({
	    accountData: {
	      attachment_extension_config: {
	        extensions
	      }
	    }
	  });

	  await renderComponent(this, ITEMS.DERIVED_ATTACHMENT_HINT_ITEM);

	  // Fixture item 316 has derived: true custom_attachment with allowed_file_types matching extensions; hint shows first 4 then +1 (attachment-hint displayLimit is 4)
	  // TC-61805619 Verify attachment-hint-text shows same file types as currentAccount attachment_extension_config and form field allowed_file_types (derived attachment field)
	  assert.equal(
	    CustomAttachmentInfo.fileFields.objectAt(0).hintText,
	    't:fs.request_items.catalog_detail.sr_attachment_hint:().pdf, .csv, .docx, .jpg +1',
	    'Attachment hint text shows same file types as currentAccount.attachment_extension_config and form field allowed_file_types for derived attachment field'
	  );
	})

	test('[test-id: 61783068, 61783101, 61783102, 61783096, 61783066, 61783072][FCT] Verify agent can upload file with different types and sizes', async function(assert) {
	  assert.expect(4);		
	  const files = [
        makeFile('1.pdf', 'application/pdf'),
        makeFile('2.png', 'image/png', 200),
        makeFile('3.jpg', 'image/jpeg', 300),
        makeFile('4.jpeg', 'image/jpeg', 400),
        makeFile('5.docx', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 500),
	  ];
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);

      await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: files });
	  await settled();

	  // TC-61783072 Verify agent can see list of uploaded files with name, size, and type
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).sizeText,'(1 KB)',  'File size is shown');
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).nameText, '1.pdf', 'File name with type shown')

	  //TC-61783068 Verify agent can upload multiple files up to allowed limit
	  // TC-61783101 Verify agent can upload files with different sizes
	  // TC-61783102 Verify agent can upload files with different types
	  // TC-61783096 Verify agent can upload files with different extensions
	  // TC-61783066 Verify agent can upload files
	  assert.notOk(CustomFields.errorFields.length, 'No error shown');
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length, 5, 'Able to upload multiple files up to allowed limit set by Admin with different types and sizes');
	  
	});

	test('[test-id: 61783094, 61783073][FCT] Verify agent can remove files before submitting and upload files after removing some', async function(assert) {
	  assert.expect(3);	
	  const deleteAttachment = sinon.fake();
	  this.server.delete('/api/_/attachments/:id', deleteAttachment);
	  await renderComponent(this, ITEMS.CUSTOM_ATTACHMENT_ITEM);
	  const files = [
	    makeFile('1.pdf', 'application/pdf'),
	    makeFile('2.png', 'image/png'),
	  ];

	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: files });
	  await settled();

	  await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(1).deleteFile();
	  await settled();
	  await CustomAttachmentInfo.fileFields.objectAt(0).attachments.objectAt(0).deleteFile();
	  await settled();
	  assert.ok(deleteAttachment.calledTwice, 'Attachment delete API called twice');

	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length,0, 'Able remove files before submitting');
	  await CustomAttachmentInfo.fileFields.objectAt(0).addAttachment({ files: [makeFile('3.pdf', 'application/pdf')] });
	  await settled();
	  assert.equal(CustomAttachmentInfo.fileFields.objectAt(0).attachments.length,1, 'Able to upload files after removing some');
	  
	});




	/**
	 * Test for shared nested field collision bug
	 * Bug: When main item and additional item have fields with same IDs, nested dropdowns fail to open
	 * Fix: Prepend formId to field IDs to make them unique across service items
	 */
	test('it should render nested fields correctly when main and additional items have shared field IDs', async function(assert) {
		stubCurrentAccount({ temp_features: [] });
		this.set('onModelSaveCallback', sinon.spy());

		const level1Field = 'dep_shared_field_level_1';
		const level2Field = 'cd_02_dep_shared_field_level_2';
		const level3Field = 'cd_01_dep_shared_field_level_3';

		// Render the main item (234) - a bundle with shared nested fields
		await renderComponent(this, ITEMS.SHARED_NESTED_MAIN_ITEM);
		await waitFor('.custom-fields');

		// ===== TEST MAIN ITEM NESTED FIELDS =====
		// Level 1 should be visible
		assert.dom(`[data-test-field-name="${customFieldPrefix}${level1Field}"]`).exists('Main item: Level 1 field is visible');

		// Select Level 1 → Level 2 should appear
		await FormFields.selectSingle(`${customFieldPrefix}${level1Field}`, 0);
		assert.dom(`[data-test-field-name="${customFieldPrefix}${level2Field}"]`).exists('Main item: Level 2 field appears after selecting Level 1');

		// Select Level 2 → Level 3 should appear
		await FormFields.selectSingle(`${customFieldPrefix}${level2Field}`, 0);
		assert.dom(`[data-test-field-name="${customFieldPrefix}${level3Field}"]`).exists('Main item: Level 3 field appears after selecting Level 2');

		// ===== TEST ADDITIONAL ITEM NESTED FIELDS =====
		// Wait for additional items to load and expand
		await waitFor('[data-test-id="child-items-container"]');
		await CatalogDetail.additionalItems.items.objectAt(0).selectItem();
		await CatalogDetail.additionalItems.items.objectAt(0).toggleAccordion();
		assert.ok(CatalogDetail.additionalItems.items.objectAt(0).panelVisible, 'Additional item panel is expanded');
		// Selectors for additional item fields
		const additionalLevel1 = `[data-test-id="child-items-container"] [data-test-field-name="${additionalItemCustomFieldPrefix}${level1Field}"]`;
		const additionalLevel2 = `[data-test-id="child-items-container"] [data-test-field-name="${additionalItemCustomFieldPrefix}${level2Field}"]`;
		const additionalLevel3 = `[data-test-id="child-items-container"] [data-test-field-name="${additionalItemCustomFieldPrefix}${level3Field}"]`;

		// Level 1 should be visible
		await waitFor(additionalLevel1);
		assert.dom(additionalLevel1).exists('Additional item: Level 1 field is visible');

		// Select Level 1 → Level 2 should appear (THIS FAILED BEFORE THE FIX due to field ID collision)
		await clickTrigger(additionalLevel1);
		await selectChoose(additionalLevel1, '.ember-power-select-option', 0);
		await settled();
		assert.dom(additionalLevel2).exists('Additional item: Level 2 field appears after selecting Level 1');

		// Select Level 2 → Level 3 should appear
		await clickTrigger(additionalLevel2);
		await selectChoose(additionalLevel2, '.ember-power-select-option', 0);
		await settled();
		assert.dom(additionalLevel3).exists('Additional item: Level 3 field appears after selecting Level 2');
	});

	test('canFetchSlotAvailability returns false when preview is true', async function(assert) {
		stubCurrentAccount({ features: ['cmdb'] });
		this.server.loadFixtures('loanerItemSlots');
		let model = this.store.peekRecord('service-item', ITEMS.LOANER_ITEM);
		this.set('model', model);
		this.set('onCancel', () => {});
		const srForm = this.owner.lookup('service:sr-form');
		const performStub = sinon.stub(srForm.fetchSlotAvailability, 'perform');

		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@preview={{true}}
				@onCancel={{this.onCancel}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

		await waitFor('[data-test-field-name="fromDate"]');
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days');
		const fromDate = nextDay.format('YYYY-MM-DD');
		const fromDateArr = fromDate.split('-');
		await FormFields.calendarSelectAnySingleDate('fromDate', fromDateArr[1] - 1, fromDateArr[0], fromDate);
		await settled();

		assert.notOk(performStub.called, 'fetchSlotAvailability.perform should not be called when preview is true');
		performStub.restore();
	});

	test('canFetchSlotAvailability returns true for D42 item with configs when cmdb and isD42Enabled', async function(assert) {
		stubCurrentAccount({ isD42Enabled: true, features:["hardware_asset_management"] });
		this.server.loadFixtures('loanerItemSlots');
		let model = this.store.peekRecord('service-item', ITEMS.LOANER_ITEM);
		model.set('configs', { device_type_id: 1 });
		this.set('model', model);
		const srForm = this.owner.lookup('service:sr-form');
		const performStub = sinon.stub(srForm.fetchSlotAvailability, 'perform');

		await render(hbs`
			<div id="new-sr-sidebar"></div>
			<ModuleServiceRequest::Detail
				@item={{this.model}}
				@wormholeQtyTo="new-sr-sidebar"
				@wormholeBtnsTo="sr-btn-container" />
			<section class="btn-container flex" id="sr-btn-container"></section>
		`);

		await waitFor('[data-test-field-name="fromDate"]');
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days');
		const fromDate = nextDay.format('YYYY-MM-DD');
		const fromDateArr = fromDate.split('-');
		await FormFields.calendarSelectAnySingleDate('fromDate', fromDateArr[1] - 1, fromDateArr[0], fromDate);
		await settled();

		assert.ok(performStub.called, 'fetchSlotAvailability.perform should be called when D42 enabled and item has configs with device_type_id');
		performStub.restore();
	});
});
