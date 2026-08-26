import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, getContext, settled, triggerKeyEvent, waitUntil } from '@ember/test-helpers';
import sinon from 'sinon';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { A } from '@ember/array';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import window, { setupWindowMock } from 'ember-window-mock';

import NewTicket, { LF_MULTI_BO_LAZY_PAGINATION_FIELD } from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';
import departments from 'freshservice/mirage/fixtures/user-departments';
import autoCompleteDepartments from 'freshservice/mirage/fixtures/autocomplete-departments';
import requesters from 'freshservice/mirage/fixtures/requesters';
import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';

import { MODULE_URLS } from 'freshservice/utils/common';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import { MAX_ASSOCIATIONS } from 'freshservice/constants/app-components/associate-assets';

const MOCK_DATA = {
	newTicket: {
		requesterId: 'support@freshservice.com',
		requesterId_Invalid: 'invalidaddress@invalidemail.com',
		subject: 'Test Subject',
		description: 'Test Description',
		tags: 'Tag',
		attachment: 'new attachment.png',
		requesterName: 'new_requester',
		requesterLastName: 'last_name',
		email: 'new_requester@gmail.com',
		requesterInputResult: 'new_requester <new_requester@gmail.com>',
		requesterInputResultFullName: 'new_requester last_name <new_requester@gmail.com>',
		customText: 'Custom text',
		customNumber: 9223372036854775807
	}
};

function getSampleCustomObjects() {
	let customObjArr = [];
	for(let i=0; i<30; i++) {
		customObjArr.push({id: i, value: `test custom object record ${i}`});
	}
	return customObjArr;
}

const workspaceFieldMock = () =>  deepCloneNestedObject({
    id: 3380,
    label: "Workspace",
    description: "Default Workspace",
    field_type: "default_workspace",
    position: 0,
    workspace_id: 1,
    name: "workspace_id",
    default_field: true,
    choices: [],
    nested_fields: [],
    sections: [],
});

const MOCK_ERRORS = {
	CLOSURE_RULES_FAILURE: {
		code: "violated_closure_rules",
		description: {
			'check_ticket_time_tracker': 'A time entry should be added',
		},
		message: "Closure rules violated"
	},
	BLOCKED_USER_FAILURE: {
		code: "blocked_user_cannot_create_ticket",
		filed: 'Base',
		message: "Blocked user cannot create ticket",
	},
	CONTACT_OF_DIFFERENT_CLIENT_FAILURE: {
		code: "user_email_not_belongs_to_client",
		message: "This contact is already mapped to another client. Check the email address and try again.",
		field: "email"
	},
	DOMAIN_MAPPED_TO_ANOTHER_CLIENT_FAILURE: {
		code: "domain_mapped_to_another_client",
		message: "This email domain is already mapped to another client. Check the email address and try again",
		field: "email"
	},
	BUSINESS_RULES_FAILURE: {
		code: 'violated_business_rules',
		description: {
				"field_is_disabled": "status",
				"field_is_mandatory": "agent",
				"field_is_invalid": "source",
				"custom_validation": "custom message"
		},
		message: 'Business Rules Violated'
	},
	FIELD_SPECIFIC_ERROR: {
		code: "invalid_value",
		message: "It should be in the 'valid email address' format",
		field: "email"
	},
	CUSTOM_FIELD_SPECIFIC_ERROR: {
		code: "invalid_value",
		message: "It should be in the 'valid text field' format",
		field: "cf_cust_text"
	},
	FORBIDDEN: { status: '403' },
	SERVER_ERROR: { status: '500' }
};

const hasAllTypesOfFields = (assert) => {
	let assertions = [...NewTicket.allTypesOfFields.default, ...NewTicket.allTypesOfFields.custom, NewTicket.allTypesOfFields.additional];
	assertions.forEach((assertion) => assert.ok(assertion))
	assert.ok(NewTicket.customContentFields.length > 0);
};

const renderComponent = async (page) => {
	let context = getContext();
	context.set('page', page);
	await render(
		hbs`<UiComponents::CommonModule::NewForm @config={{this.config}} @page={{this.page}} @buttonsTargetId="form-footer" @majorIncidentModule = {{this.majorIncidentModule}}/>`
	);
	await settled();
};

const loadDefaultFields = () => {
	let context = getContext();
	context.server.get('/api/_/ticket_form_fields', () => ({
		ticket_fields: defaultFormFields
	}));
}

const requesterSearchStub = (context) => {
	const requestersUrl = '/search/autocomplete/requesters';
		let requestHandlerStub = sinon.stub().returns({ results: requesters});
		context.server.get('/search/autocomplete/requesters', requestHandlerStub);
	return {
		requestersUrl,
		requestHandlerStub
	};
}

module('Integration | Component | ui-components/common-module/new-form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function () {
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);
	});

	hooks.beforeEach(async function () {
		const enabledFeatures = {
			temp_features: []
		};
		stubCurrentAccount(enabledFeatures);
		stubRouter();

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('ticketFormFields');

		this.set('config', {
			module: MODULE_CONFIG.module,
			excludedFields: TICKET_EXCLUDED_FIELDS,
			defaultSelectedOptions: TICKET_DEFAULT_SELECTED_OPTIONS,
			listView: 'tickets.view',
			detailsView: MODULE_URLS.tickets,
			fieldsMap: NEW_TICKET_FIELDS_MAP,
			fieldConfig: NEW_TICKET_FILED_CONFIG,
			formTitle: 'fs.tickets.new_incident'
		});
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.owner.destroy('service:store');
		this.owner.destroy('service:marketplaceAdapter');
		window.localStorage.removeItem('storage:tickets/canned-response');
		delete window.WorkspaceStrategiesUtils;
		resetStorages();
	});

	// 1.
	test('Should show all fields when new form is rendered', async function (assert) {
		await renderComponent();

		hasAllTypesOfFields(assert);
	});

	// 2.
	test('Verify default values pre filled in the form', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', '[Status] field is selected with default value - Open');

		let sourceField = await FormFields.getDataForField('source', true);
		assert.equal(sourceField.selected, 'Phone', '[Source] field is selected with default value - Phone');

		let urgencyField = await FormFields.getDataForField('urgency', true);
		assert.equal(urgencyField.selected, 'Low', '[Urgency] field is selected with default value - Low');

		let impactField = await FormFields.getDataForField('impact', true);
		assert.equal(impactField.selected, 'Low', '[Impact] field is selected with default value - Low');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.equal(priorityField.selected, 'Low', '[Priority] field is selected with default value - Low');
	});

	// 3.
	test('Department field should be set automatically when requester field is set', async function (assert) {
		loadDefaultFields();

		await renderComponent();

		await FormFields.autocompleteSelectMultiple("requesterId", MOCK_DATA.newTicket.requesterId, '0');

		assert.equal(NewTicket.departmentText, departments[0].name);
	});

	// 4.
	test('Department field should be set to empty if no department is linked to selected requester', async function (assert) {
		loadDefaultFields();
		this.server.get('/itil/departments/user_departments', [{id: '', name: '' }]);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple("requesterId", MOCK_DATA.newTicket.requesterId, '0');
		assert.notOk(NewTicket.isDepartmentSelected);
	});

	// 5.
	skip('Should be able to save the form when all the details are filled', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		const accountWithDepartmentSearchEnabled = {
			features: ['department_search'],
		};
		stubCurrentAccount(accountWithDepartmentSearchEnabled);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await NewTicket.openCannedResponseModal();
		await NewTicket.insertCannedResponseWithAttachment.objectAt(1).click();
		await FormFields.selectSingle('source', '0');
		await FormFields.selectSingle('status', '0');
		await FormFields.selectSingle('urgency', '0');
		await FormFields.selectSingle('impact', '0');
		await FormFields.selectSingle('priority', '0');
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');
		await FormFields.selectSingle('category', '0');
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await NewTicket.fillCustomNumberField(MOCK_DATA.newTicket.customNumber);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newTicket.tags, '0');
		await NewTicket.addAttachment(MOCK_DATA.newTicket.attachment);
		await NewTicket.addCCBtn();
		await NewTicket.addCCInput();
		await NewTicket.fillAddCCInput(MOCK_DATA.newTicket.email);
		await NewTicket.addCCEmail();
		await NewTicket.hideCCBtn();

		assert.ok(NewTicket.descriptionContent.includes(MOCK_DATA.newTicket.description),
			'Description contains given text as expected');
		assert.ok(NewTicket.descriptionContent.includes(cannedResponsesWithDetails[1].content),
			'Description contains canned response text as expected');
		assert.equal(NewTicket.attachmentsCount, 1 + 1,
			'2 attachments (1 from canned response, 1 from manual)  are found as expected');
		// once ember route is completed for ticket details page we need to assert for route navigation check
		await NewTicket.save();

		assert.ok(successFlashSpy.calledOnce, 'Ticket is created');
	});

	// 6.
	test('Should create new requester when create requester button is clicked with data ', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		assert.ok(NewTicket.hasRequestor);

		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description)
		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterName);

		assert.ok(document.querySelector('.add-new-requester-btn'));

		await click(document.querySelector('.add-new-requester-btn'));

		assert.ok(document.querySelector('.add-new-requester-modal'));

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.newTicket.requesterName)
		await NewTicket.fillRequesterModalEmail(MOCK_DATA.newTicket.email);
		await NewTicket.requesterModalCreateButton();

		const requesterName = document.querySelector('[data-test-field-name="requesterId"] .ember-power-select-selected-item').innerText.trim();
		assert.equal(requesterName, MOCK_DATA.newTicket.requesterInputResult);

		await NewTicket.save();

		assert.ok(NewTicket.requesterFieldDetailsPage);
	});

	// 7.
	test('Should create new ticket and reset form when submit and new button is clicked with data', async function (assert) {
		loadDefaultFields();
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle("source", '0');
		await FormFields.selectSingle("status", '0');
		await FormFields.selectSingle("urgency", '0');
		await FormFields.selectSingle("impact", '0');
		await FormFields.selectSingle("priority", '0');
		await FormFields.selectSingle("groupId", '0');
		await FormFields.selectSingle("responderId", '0');
		await FormFields.selectSingle("departmentId", '0');

		await NewTicket.submitDropDown();
		await NewTicket.saveAndNew();
		assert.ok(successFlashSpy.calledOnce);

		// Checking for form resets
		let statusField = await FormFields.getDataForField('status', true);
		let urgencyField = await FormFields.getDataForField('urgency', true);
		let sourceField = await FormFields.getDataForField('source', true);
		let impactField = await FormFields.getDataForField('impact', true);
		let priorityField = await FormFields.getDataForField('priority', true);
		let requesterField = await FormFields.getDataForField('requesterId', true);

		assert.equal(statusField.selected, 'Open', '[Status] field is selected with default value');
		assert.equal(requesterField.selected, null, '[Requester] field is reset');
		assert.equal(urgencyField.selected, 'Low', '[Urgency] field is selected with default value');
		assert.equal(sourceField.selected, 'Phone', '[Source] field is selected with default value');
		assert.equal(impactField.selected, 'Low', '[Impact] field is selected with default value');
		assert.equal(priorityField.selected, 'Low', '[Priority] field is selected with default value');
	});

	// 8.
	skip('Should create new ticket with closed status when submit and new button is clicked with data', async function (assert){
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment().add(1, 'days').format("YYYY-MM-DD");
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('source', '0');
		await FormFields.selectSingle('status', '3');

		let fieldDetails = await FormFields.getDataForField('status', true);
		assert.equal(fieldDetails.selected, 'Closed', 'Updated [Status] field is selected value as Closed');

		await FormFields.selectSingle("urgency", '0');
		await FormFields.selectSingle("impact", '0');
		await FormFields.selectSingle("priority", '0');
		await FormFields.selectSingle("groupId", '0');
		await FormFields.selectSingle("responderId", '0');
		await FormFields.selectSingle("departmentId", '0');
		await FormFields.selectSingle("category", '0');
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await NewTicket.fillCustomNumberField(MOCK_DATA.newTicket.customNumber);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2'); // section2
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		await FormFields.calendarSelectSingleDate('customFields.sec_2_datetime', nextDay);
		await FormFields.autocompleteSelectMultiple("tags", MOCK_DATA.newTicket.tags, '0');

		await NewTicket.submitDropDown();
		await NewTicket.saveAndClose();

		assert.ok(successFlashSpy.calledOnce);

		this.owner.destroy('service:moment');
	});

	// 9.
	test('Should be able to associate Asset', async function (assert) {
		this.server.createList('asset', 2);
		this.payloadAssetData = [];
		this.server.post('/api/_/tickets', (schema, request) => {
			const ticketData = JSON.parse(request.requestBody);
			this.payloadAssetData = ticketData.assets;
			const ticket = schema.create('ticket', { ...ticketData });
			return ticket;
		});

		const TEST_ACCOUNT = {
			features: ['cmdb']
		};
		stubCurrentAccount(TEST_ACCOUNT);
		const currentUser = {
			privileges: ['view_ci'],
			workspaceIds: [2,3,8]
		};
		stubCurrentUser(currentUser);
		loadDefaultFields();
		const successFlashSpy = spyFlashMessage('success'),
			dangerFlashSpy = spyFlashMessage('danger');

		await renderComponent();

		await FormFields.autocompleteSelectMultiple("requesterId", MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		assert.ok(NewTicket.hasAssociateAsset, "Associate asset link is visible");

		// should not able able to open associate asset
		const initialValue = MAX_ASSOCIATIONS;
		this.set(MAX_ASSOCIATIONS, 0);
		await NewTicket.openAssetModal();
		await dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.assets.associate_assets.max_associations'));
		this.set(MAX_ASSOCIATIONS, initialValue);

		await NewTicket.openAssetModal();
		await NewTicket.modalCancel() //check for cancelling associate asset modal
		await NewTicket.openAssetModal();
		await NewTicket.modalClose(); //check for side modal closing functionality

		assert.equal(NewTicket.assetsCount, 0, 'No Associated Assets are visible');

		await NewTicket.openAssetModal();
		await NewTicket.assetCheckbox();
		await NewTicket.modalSubmit();

		assert.equal(NewTicket.assetsCount, 2, '2 Assets are Associated');

		await NewTicket.save();
		assert.equal(this.payloadAssetData.length, 2, '2 Associated Assets are successfully sent in the create ticket api payload data');
		assert.ok(successFlashSpy.calledOnce, "Ticket is created");
	});

	// 10.
	test('Should be able to delete Asset', async function (assert) {
		this.server.createList('asset', 2);

		const TEST_ACCOUNT = {
			features: ['cmdb']
		};
		stubCurrentAccount(TEST_ACCOUNT);
		const currentUser = {
			privileges: ['view_ci']
		};
		stubCurrentUser(currentUser);
		loadDefaultFields();
		await renderComponent();

		assert.ok(NewTicket.hasAssociateAsset, "Associate asset link is visible");

		await NewTicket.openAssetModal();
		await NewTicket.assetCheckbox();
		await NewTicket.modalSubmit();

		await NewTicket.removeAsset();
		assert.equal(NewTicket.assetsCount, 1, 'Asset is removed');
	});

	// 11.
	test('Verify form submit failure case - Closure rules (400 Bad Request)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.CLOSURE_RULES_FAILURE] }, 400);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.closure_rules_generic_error', {module: this.intl.moduleName(this.config.module), openStatusLabel:'Open',statusLabel:'Status'}), {destroyOnClick: false, sticky: true}),
			'Ticket creation failed with closure rules error, as expected, with 400');
	});

	// 12.
	test('Verify form submit failure case - Business rules (400 Bad Request)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.BUSINESS_RULES_FAILURE] }, 400);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnce, 'Ticket creation failed with business rules error, as expected, with 400');
	});

	// 13.
	test('Verify form submit failure case - (403 Forbidden)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.FORBIDDEN] }, 403);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.invalid_privilege'), undefined),
			'Ticket creation failed with unauthorized error, as expected, with 403');
	});

	// 14.
	test('Verify form submit failure case - (500 Server Error)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong'), undefined),
			'Ticket creation failed with server error, as expected, with 500');
	});

	// 15.
	test('Should be able to add CC email', async function(assert) {
		loadDefaultFields();
		await renderComponent();

		assert.ok(document.querySelector('#add-cc-btn'), 'Should show Add CC button');

		await NewTicket.addCCBtn();

		assert.ok(document.querySelector('#hide-cc-btn'), 'Should show Hide CC button after clicking add CC button');

		await NewTicket.requesterInput();
		await NewTicket.addCCInput();
		await NewTicket.fillAddCCInput(MOCK_DATA.newTicket.email);
		await NewTicket.addCCEmail();

		assert.equal(NewTicket.addCCText, MOCK_DATA.newTicket.email);

		await NewTicket.hideCCBtn();
		assert.ok(document.querySelector('#add-cc-btn'), 'Should show Add CC button after clicking Hide CC button');

		let addCCWrapperCount = document.querySelector('.add-cc-wrapper').childElementCount;

		assert.equal(addCCWrapperCount, 0);

	});

	// 16.
	test('it should be able to handle marketplace interface api trigger', async function(assert) {
		loadDefaultFields();
		await renderComponent('newTicket');
		assert.ok(NewTicket.hasSubject);
		let apiOptions = {
			field: 'subject',
			fieldValue: null,
		}
		this.marketplaceAdapter.triggerAction('newTicket', 'hide', apiOptions);
		await settled();

		assert.ok(NewTicket.subjectHidden);
		this.marketplaceAdapter.triggerAction('newTicket', 'show', apiOptions);
		await settled();

		assert.ok(NewTicket.hasSubject);
	});

	// 17.
	test('it should be able to handle marketplace setValue api trigger', async function(assert) {
		loadDefaultFields();
		await renderComponent('newTicket');
		this.marketplaceAdapter.triggerAction('newTicket', 'setValue', { field: 'subject', fieldValue: 'test subject' });
		this.marketplaceAdapter.triggerAction('newTicket', 'setValue', { field: 'customFields.source', fieldValue: '1' });
		await settled();

		assert.dom('[data-test-field-name="subject"] input').hasValue('test subject');
		assert.dom('[data-test-field-name="source"] .ember-power-select-selected-item').hasText('Phone');
	});

	// 18.
	test('should be able select department field when rendered as auto complete field', async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 1;
			},
		}
		loadDefaultFields();
		const accountWithDepartmentSearchEnabled = {
			features: ['department_search'],
		};
		stubCurrentAccount(accountWithDepartmentSearchEnabled);

		await renderComponent();

		const department = autoCompleteDepartments.departments[0];

		await FormFields.autocompleteSelectMultiple('departmentId', department.value, '0');

		let departmentField = await FormFields.getDataForField('departmentId', true);

		assert.equal(departmentField.selected, department.value, '[Department] field is selected');
		this.owner.destroy('service:current-account');
	});

	// 19.
	test('Should be able to open add new requester modal through add new requester link', async function(assert) {
		loadDefaultFields();
		await renderComponent();

		await NewTicket.addNewRequesterLink();

		assert.ok(NewTicket.hasAddNewRequesterModal);
	});

	// 20.
	test('Should not show type field when visible_type_field is set to false by ticket form fields API', async function (assert) {
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'false'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();

		assert.notOk(NewTicket.hasTypeField);
	});

	// 21.
	test('Should show type field when visible_type_field is set to true by ticket form fields API', async function (assert) {
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();

		assert.ok(NewTicket.hasTypeField);

		const typeField = await FormFields.getDataForField('type', true);
		assert.equal(typeField.selected, this.intl.moduleName('incident', { capital: true }), '[Type] field is selected with default value Incident');
	});

	// 22.
	test('Should show request for field when type selected is Service request', async function (assert) {
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();

		assert.notOk(NewTicket.hasRequestedFor); // When type is Incident this field should be hidden

		await FormFields.selectSingle('type', '1');

		const typeField = await FormFields.getDataForField('type', true);
		assert.equal(typeField.selected, this.intl.moduleName('service_request', { capital: true }), '[Type] field is selected with Service Request');

		assert.ok(NewTicket.hasRequestedFor);
	});

	// 23.
	test('Should be able to select request for field when type selected is Service request', async function (assert) {
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();

		assert.notOk(NewTicket.hasRequestedFor); // When type is Incident this field should be hidden

		await FormFields.selectSingle('type', '1');

		await FormFields.autocompleteSelectMultiple('requestedForId', requesters[0].details, '0');

		const requestForField = await FormFields.getDataForField('requestedForId', true);
		assert.equal(requestForField.selected, requesters[0].details, 'Will be able update [Request For] field when type is Service Request');
	});

	//24.
	test('Should be able to reset the agent upon changing group in which agent is not present', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		await FormFields.selectSingle('groupId', '1');
		await FormFields.selectSingle('responderId', '1');
		const responderId1 = await FormFields.getDataForField('responderId', true);
		assert.equal(responderId1.selected, 'Thomas');

		await FormFields.selectSingle('groupId', '2');
		const responderField = await FormFields.getDataForField('responderId', true);
		assert.equal(responderField.selected, null);

	});

	//25.
	// This has been failing after BA restriction flag clean up, This has to be revisited
	skip('Should not reset the agent upon changing group in which agent is present', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		await FormFields.selectSingle('groupId', '1');
		await FormFields.selectSingle('responderId', '1');
		const responderId1 = await FormFields.getDataForField('responderId', true);
		assert.equal(responderId1.selected, 'Thomas');


		await FormFields.selectSingle('groupId', '3');
		const responderId2 = await FormFields.getDataForField('responderId', true);
		assert.equal(responderId2.selected, 'Thomas');

	});

	//26.
	test('Should reset the child section value upon changing parent section', async function (assert) {
		await renderComponent();
		// Selecting parent section field with `First choice` and setting values for child fields of first choice
		await FormFields.selectSingle('customFields.cust_sec_parent_dd_2', '1');
		const custSecParentDd2 = await FormFields.getDataForField('customFields.cust_sec_parent_dd_2', true);
		assert.equal(custSecParentDd2.selected, 'First Choice');

		await NewTicket.fillSection3TextField('Sec 3 Text 1');
		assert.ok(NewTicket.fillSection3TextField, 'Sec 3 Text 1');

		await FormFields.selectSingle('customFields.sec_3_dd_1', 1);
		const custSecChildDd2 = await FormFields.getDataForField('customFields.sec_3_dd_1', true);
		assert.equal(custSecChildDd2.selected, '1 Choice')

		// Updating section parent from first choice to second choice which will reset the previously selected choice `First choice` child fields to null
		await FormFields.selectSingle('customFields.cust_sec_parent_dd_2', '2');
		const custSecParentDd = await FormFields.getDataForField('customFields.cust_sec_parent_dd_2', true);
		assert.equal(custSecParentDd.selected, 'Second Choice');

		// Again selecting `First choice` to assert child fields with null
		await FormFields.selectSingle('customFields.cust_sec_parent_dd_2', '1');
		const custSecParentDd3 = await FormFields.getDataForField('customFields.cust_sec_parent_dd_2', true);
		assert.equal(custSecParentDd3.selected, 'First Choice');

		assert.ok(NewTicket.fillSection3TextField, null);
		assert.ok(custSecChildDd2.selected, null)

	});

	// 27.
	test('Should not show add new requester field when agent_cannot_add_requester is set to true', async function (assert) {
		loadDefaultFields();
		const accountWithAgentCannotAddRequesterEnabled = {
			temp_features: ['agent_cannot_add_requester'],
		};
		stubCurrentAccount(accountWithAgentCannotAddRequesterEnabled);
		await renderComponent();

		assert.notOk(NewTicket.hasAddNewRequesterLink);
	});

	// 28.
	skip('Should create new ticket with resolved status when submit and resolve button is clicked with data', async function (assert){
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		const successFlashSpy = spyFlashMessage('success');

		const currentUser = {
			privileges: []
		};

		stubCurrentUser(currentUser);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('source', '0');
		await FormFields.selectSingle('status', '2');

		let fieldDetails = await FormFields.getDataForField('status', true);
		assert.equal(fieldDetails.selected, 'Resolved', 'Updated [Status] field is selected value as Resolved');

		await FormFields.selectSingle("urgency", '0');
		await FormFields.selectSingle("impact", '0');
		await FormFields.selectSingle("priority", '0');
		await FormFields.selectSingle("groupId", '0');
		await FormFields.selectSingle("responderId", '0');
		await FormFields.selectSingle("departmentId", '0');
		await FormFields.selectSingle("category", '0');
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await NewTicket.fillCustomNumberField(MOCK_DATA.newTicket.customNumber);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		await FormFields.calendarSelectSingleDate('customFields.sec_2_datetime', nextDay);
		await FormFields.autocompleteSelectMultiple("tags", MOCK_DATA.newTicket.tags, '0');

		await NewTicket.submitDropDown();
		await NewTicket.saveAndResolve();

		assert.ok(successFlashSpy.calledOnce);
		this.owner.destroy('service:moment');
	});

	//29
	test('department should be update for values set in requested for field when type is Service Request', async function (assert) {
		this.server.get(`/itil/departments/user_departments?id=${requesters[0].id}`, [departments[0]]);
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();
		await FormFields.selectSingle('type', '1');

		await FormFields.autocompleteSelectMultiple('requestedForId', requesters[0].details, '0');
		assert.equal(NewTicket.departmentText, departments[0].name, 'Department field is updated based on requester selected');
		assert.ok(NewTicket.isDepartmentSelected);
		});

	//30
	test('Department should be update for values set in requester field when type is Incident', async function (assert) {
		this.server.get(`/itil/departments/user_departments?id=${requesters[0].id}`, [departments[0]]);
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));

		await renderComponent();
		let departmentField = await FormFields.getDataForField('departmentId', true);
		assert.equal(departmentField.selected, null, '[Department] field is not selected');

		await FormFields.autocompleteSelectMultiple("requesterId", MOCK_DATA.newTicket.requesterId, '0');

		assert.equal(NewTicket.departmentText, departments[0].name, 'Department field is updated based on requester selected');
		assert.ok(NewTicket.isDepartmentSelected);
	});

	//31
	test('Should create new requester when combination of email formats used on add requester modal', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		assert.ok(document.querySelector('.add-new-requester-btn'));

		await click(document.querySelector('.add-new-requester-btn'));

		assert.ok(document.querySelector('.add-new-requester-modal'));

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.newTicket.requesterName)
		await NewTicket.fillRequesterModalLastName(MOCK_DATA.newTicket.requesterLastName)
		await NewTicket.fillRequesterModalEmail(MOCK_DATA.newTicket.email);
		await NewTicket.requesterModalCreateButton();
		let requesterField = await FormFields.getDataForField('requesterId', true);
		assert.equal(requesterField.selected, MOCK_DATA.newTicket.requesterInputResultFullName, '[Requester] is created');
	});

	//32
	test('Should be able to save the form combination of email formats used on addCC and requester field', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		loadDefaultFields();
		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterInputResultFullName);
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await NewTicket.addCCBtn();
		await NewTicket.addCCInput();
		await NewTicket.fillAddCCInput(MOCK_DATA.newTicket.requesterName + ' <'+ MOCK_DATA.newTicket.email +'>');
		await NewTicket.addCCEmail();

		const addCCInput = document.querySelector('[data-test-field-name="ccEmails"] .ember-power-select-multiple-option').innerText.trim();
		assert.equal(addCCInput, MOCK_DATA.newTicket.requesterInputResult);

		await NewTicket.save();
		assert.ok(successFlashSpy.calledOnce, 'Ticket is created');
	});

	//33
	skip('Enter action inside text field should trigger form submit', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterInputResultFullName);
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);

		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await triggerKeyEvent('[data-test-field-name="customFields.cust_text"]', 'keyup', 'Enter');
		assert.ok(true);
	});

	//34
	skip('Enter action inside text field should trigger form submit for add new requester modal', async function (assert) {
		loadDefaultFields();
		await renderComponent();

		assert.ok(NewTicket.hasRequestor);

		await NewTicket.addNewRequesterLink();

		await NewTicket.fillRequesterModalLastName(MOCK_DATA.newTicket.requesterLastName)
		await NewTicket.fillRequesterModalEmail(MOCK_DATA.newTicket.email);

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.newTicket.requesterName)
		await triggerKeyEvent('[data-test-field-name="firstName"]', 'keyup', 'Enter');
		assert.ok(true);
	});

	//35
	test('Show error toaster message for invalid field value', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.FIELD_SPECIFIC_ERROR] }, 400);

		loadDefaultFields();
		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterId_Invalid);
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.validation.invalid_value', {property: 'Requester'}), { destroyOnClick: false,	sticky: true }), 'Ticket creation failed with error toaster, as expected, with 400');

	});

	//36
	test('Show error toaster message for invalid custom field value', async function (assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.CUSTOM_FIELD_SPECIFIC_ERROR] }, 400);

		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment().add(1, 'days').format("YYYY-MM-DD");

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('source', '0');
		await FormFields.selectSingle('status', '0');

		await FormFields.selectSingle("priority", '0');
		await FormFields.selectSingle("responderId", '0');
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await NewTicket.fillCustomNumberField(MOCK_DATA.newTicket.customNumber);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2'); // section2
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		await FormFields.calendarSelectSingleDate('customFields.sec_2_datetime', nextDay);

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.validation.invalid_value', {property: 'CUST TEXT'}), { destroyOnClick: false,	sticky: true }), 'Ticket creation failed with error toaster, as expected for custom field, with 400');
		this.owner.destroy('service:moment');

	});

	// 37.
	test('Should change between type field and check requested for Id when service request is enabled', async function (assert){
		const successFlashSpy = spyFlashMessage('success');

		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));
		this.server.get('/api/_/ticket_form_fields', () => ({
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: defaultFormFields
		}));

		await renderComponent();
		await FormFields.selectSingle('type', '1');
		await FormFields.selectSingle('type', '0');	// here type field is Incident

		const typeField = await FormFields.getDataForField('type', true);
		assert.equal(typeField.selected, this.intl.moduleName('incident', { capital: true }), '[Type] field is selected with default value Incident');

		await FormFields.selectSingle('type', '1'); //changing it to Service Request
		await FormFields.autocompleteSelectMultiple('requestedForId', requesters[0].details, '0');

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('status', '0');
		await FormFields.selectSingle("priority", '0');
		await NewTicket.save();

		assert.ok(successFlashSpy.calledOnce);
	});

	test('Should throw error toaster when user does not have ticket Privilege access', async function (assert){
		loadDefaultFields()
		const dangerFlashSpy = spyFlashMessage('danger');

		const currentUser = {
			privileges: []
		};

		stubCurrentUser(currentUser);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.errors.not_allowed')), 'Ticket creation failed with error toaster, as expected for custom field, with 400');

	});

	// L3 Bug - https://freshworks.freshrelease.com/ws/FS/tasks/FS-150487
	test('Should clear selected value when typing new search value for single select dropdown field', async function (assert){
		this.set('config.allowRenderLikeSIC', false);

		loadDefaultFields();
		stubCurrentUser();
		await renderComponent();

		let sourceField = await FormFields.getDataForField('source', true);
		let selector = '[data-test-field-name="source"]';
		assert.equal(sourceField.selected, 'Phone');

		await clickTrigger(selector);
		// ally flag is passed, so that input is visible in dom after closing power select
		assert.equal(document.querySelectorAll(`${selector} input`).length, 1);

		await clickTrigger(selector);
		await typeInSearch(selector, 'Chat');

		let searchValue = document.querySelector(`${selector} input`).value;
		assert.equal(searchValue, 'Chat');
	});

	test('Should not throw error toaster message while clicking on the cancel buttom', async function (assert){
		loadDefaultFields()
		const dangerFlashSpy = spyFlashMessage('danger');

		const currentUser = {
			privileges: []
		};

		stubCurrentUser(currentUser);

		await renderComponent();

		await NewTicket.cancel();

		assert.notOk(dangerFlashSpy.calledOnce);

	});

	test('Should not throw error toaster message while clicking on the cancel buttom even with tickets privilege enabled', async function (assert){
		loadDefaultFields()
		const dangerFlashSpy = spyFlashMessage('danger');

		const currentUser = {
			privileges: ['manage_tickets']
		};

		stubCurrentUser(currentUser);

		await renderComponent();

		await NewTicket.cancel();

		assert.notOk(dangerFlashSpy.calledOnce);

	});

	test('Should not visible type field in case of major incident', async function (assert) {
		await renderComponent();
		assert.notOk(NewTicket.hasTypeField);
	});

	test('checking loadmore function when we scroll to bottom of dropdown options if we have nextPageLink in custom lookup field', async function (assert) {
		let shouldTriggerOnce = 0;
		this.server.get('/lookup_choices', () => {
			return {
				//condition added intentionally to have lazy load items for 1 time
				next_page_link: shouldTriggerOnce++ === 0 ? 'https://lego-stage.freshworksapi.com/v1/records/search': null,
				results: getSampleCustomObjects()
			}
		})
		await renderComponent();
		let dropdownContainerWrapper = '[data-test-field-name="customFields.lf_single_bo_set1"]';
		await clickTrigger(dropdownContainerWrapper);
		let dropdownContainer = document.querySelector(`${dropdownContainerWrapper} ul`);

		assert.equal(dropdownContainer.children.length, 31);
		dropdownContainer.scrollTop = dropdownContainer.scrollHeight;
		await NewTicket.hoverElement(dropdownContainer.lastElementChild.previousElementSibling);
		assert.equal(dropdownContainer.children.length, 60);
	});

	// FS-367326 — lazy multiselect: chain next_page_link when first API page returns no results
	// Field lf_multi_bo_set1 is served by mirage/endpoints/ticket-form-fields.js via ticket-form-fields fixture.
	test('lazy-loaded multiselect autocomplete requests next pages when first page has no results', async function (assert) {
		assert.expect(3);
		stubCurrentAccount({ temp_features: ['ticket_custom_lookup'] });

		let multiLookupRequestCount = 0;
		const multiLookupRequestUrls = [];
		this.server.get('/lookup_choices', (schema, request) => {
			if (!request.url.includes('field_name=lf_multi_bo_set1')) {
				return {
					results: getSampleCustomObjects(),
					next_page_link: null
				};
			}
			multiLookupRequestCount += 1;
			multiLookupRequestUrls.push(request.url);
			if (multiLookupRequestCount === 1) {
				return {
					results: [],
					next_page_link: 'https://example.com/v1/records?page=2'
				};
			}
			return {
				results: [{ id: 88001, value: 'Second page match' }],
				next_page_link: null
			};
		});

		await renderComponent();

		const secondPageLabel = 'Second page match';
		await NewTicket.openMultiselectPaginatedDropdown(LF_MULTI_BO_LAZY_PAGINATION_FIELD);
		await waitUntil(() => NewTicket.lfMultiBoLazyPaginationHasOptionContaining(secondPageLabel), {
			timeout: 4000
		});
		assert.ok(
			NewTicket.lfMultiBoLazyPaginationHasOptionContaining(secondPageLabel),
			'option from paginated follow-up request is shown after an empty first page'
		);

		assert.equal(
			multiLookupRequestCount,
			2,
			'fetches the following page when the first lazy-load response has no results but next_page_link is present'
		);
		assert.ok(
			multiLookupRequestUrls[1]?.includes('next_page_link='),
			'second lookup request includes next_page_link (chained pagination)'
		);
	});

	test('workspace_id is added to custom lookup field link when field has workspaceId', async function (assert) {
		assert.expect(4);
		loadDefaultFields();

		// Create a custom lookup field with workspaceId and a link without workspace_id
		// Custom fields (with 'customFields.' prefix) will have workspace_id appended
		const customLookupFieldWithWorkspace = {
			id: 999,
			label: "Test Custom Lookup Field",
			description: "",
			field_type: "custom_lookup",
			position: 100,
			required_for_closure: false,
			name: "lf_test_lookup_workspace",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Test Custom Lookup Field",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			workspace_id: 123,
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6,
				link: "/lookup_choices?field_name=lf_test_lookup_workspace_1&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupFieldWithWorkspace]
		}));

		// Intercept lookup_choices API to verify workspace_id is included
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field (custom fields have 'customFields.' prefix)
		const fieldName = 'customFields.lf_test_lookup_workspace';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id is included in the API request URL for custom fields
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.ok(
			capturedRequestUrl.includes('workspace_id=123'),
			'workspace_id parameter with correct value is included in lookup_choices API request for custom fields'
		);
		assert.ok(
			capturedRequestUrl.includes('field_name=lf_test_lookup_workspace_1'),
			'Original query parameters are preserved in the link'
		);
	});

	test('workspace_id is not duplicated when it already exists in custom lookup field link', async function (assert) {
		assert.expect(4);
		loadDefaultFields();

		// Create a custom lookup field with workspaceId and a link that already contains workspace_id
		const customLookupFieldWithExistingWorkspace = {
			id: 998,
			label: "Test Custom Lookup Field With Existing Workspace",
			description: "",
			field_type: "custom_lookup",
			position: 101,
			required_for_closure: false,
			name: "lf_test_lookup_existing_ws",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Test Custom Lookup Field With Existing Workspace",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			workspace_id: 123,
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6,
				link: "/lookup_choices?field_name=lf_test_lookup_existing_ws_1&module=ticket&workspace_id=999"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupFieldWithExistingWorkspace]
		}));

		// Intercept lookup_choices API to verify workspace_id is not duplicated
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field
		const fieldName = 'customFields.lf_test_lookup_existing_ws';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id appears only once in the API request URL
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		const workspaceIdMatches = capturedRequestUrl.match(/workspace_id=/g);
		assert.equal(
			workspaceIdMatches ? workspaceIdMatches.length : 0,
			1,
			'workspace_id parameter appears only once in the link (not duplicated)'
		);
		// Verify the original workspace_id value is preserved
		assert.ok(
			capturedRequestUrl.includes('workspace_id=999'),
			'Original workspace_id value from link is preserved'
		);
	});

	test('Publish field change marketplace event', async function(assert) {
		loadDefaultFields();
		await renderComponent('newTicket');
		this.marketplaceAdapter.marketplaceEnabled['newTicket'] = true;
		this.marketplaceAdapter.triggerAction('newTicket', 'setValue', { field: 'subject', fieldValue: 'test subject' });
		await settled();

		assert.dom('[data-test-field-name="subject"] input').hasValue('test subject');
		assert.ok('New ticket - subject field changed event is published');
	});

	test('Should save properly in case of field is hidden when one WS option is present', async function (assert) {
		let formFields = A(this.server.db.ticketFormFields);
		let wsField = workspaceFieldMock();
		wsField.choices = [workspaceListData.workspaces[0]]
		formFields.push(wsField);
		this.server.get('/api/_/ws/1/ticket_form_fields', () => ({
			ticket_fields: formFields,
			meta: {
				visible_type_field: null,
				max_email_count: 50
			}
		}));
		this.server.get('/api/_/ws/8/ticket_form_fields', () => ({
			ticket_fields: formFields,
			meta: {
				visible_type_field: null,
				max_email_count: 50
			}
		}));
		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				features: ['business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterInputResultFullName);
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		assert.notOk(NewTicket.hasWorkspaceSelection);
		await NewTicket.save();
	});

	test('MSP_ENV: Requester search API should be triggered with correct query params on requester field search', async function (assert) {
		let { requestersUrl, requestHandlerStub } = requesterSearchStub(this);
		this.store.pushPayload({ workspaces: [{
	      "id": 1001,
	      "name": "HR Admin",
	      "description": "Best for managing HR cases including employee onboarding and offboarding",
	      "primary": true,
	      "state": "active",
	      "preferences": {
	          "logo_id": 1
	      },
	      "template_type": "hr",
	      "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
	      "agent_ids": [14, 15, 17],
	      "restricted": false,
	      "deletable_workspace": true,
	      "publishable_workspace": true,
	      "business_workspace": true
	     },
	     {
	      "id": 2,
	      "name": "HR Admin",
	      "description": "Best for managing HR cases including employee onboarding and offboarding",
	      "primary": true,
	      "state": "active",
	      "preferences": {
	          "logo_id": 1
	      },
	      "template_type": "hr",
	      "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
	      "agent_ids": [14, 15, 17],
	      "restricted": false,
	      "deletable_workspace": true,
	      "publishable_workspace": true,
	      "business_workspace": true
	     }] });
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 3;
			}
		}
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);
		this.set('config', {
			...this.config,
			defaultSelectedOptions: {
				...this.config.defaultSelectedOptions,
				workspaceId: 1001
			}
		});
		await renderComponent();
		let departmentField = await FormFields.getDataForField('departmentId', true);
		assert.equal(departmentField.selected, null, '[Department] field is not selected');

		await FormFields.autocompleteSelectMultiple("requesterId", MOCK_DATA.newTicket.requesterId, '0');

		let reqeustCall = requestHandlerStub.getCall(0).args[1];
		assert.ok(reqeustCall.url.includes(requestersUrl), `should call the search on ${requestersUrl} endpoint`);
		assert.equal(reqeustCall.queryParams.include_workspaces, "true", 'should call with include_workspaces=true in the queryParams');
		assert.equal(reqeustCall.queryParams.belongs_to_workspace_id, "1001", 'should call with belongs_to_workspace_id=1001 in the queryParams');
	});

	test('Should retains the global form and displays the workspace field when multiple workspace choices are available', async function (assert) {
		let formFields = A(this.server.db.ticketFormFields);
		let wsField = workspaceFieldMock();
		wsField.choices = [workspaceListData.workspaces[0]]
		formFields.push(wsField);
		this.server.get('/api/_/ws/1/ticket_form_fields', () => ({
			ticket_fields: formFields,
			meta: {
				visible_type_field: null,
				max_email_count: 50
			}
		}));

		this.server.get('/api/_/ws/8/ticket_form_fields', () => {
			formFields.filter(field => field.name === 'workspace_id')[0].choices = workspaceListData.workspaces;
			return ({
				ticket_fields: formFields,
				meta: {
					visible_type_field: null,
					max_email_count: 50
				}
			})
		});
		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				features: ['business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.ok(NewTicket.hasWorkspaceSelection);
	});

	test('MKP: Hide add new requester button using marketplace interface api ', async function(assert) {
		loadDefaultFields();
		await renderComponent('newSR');

		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		assert.ok(NewTicket.hasAddNewRequesterLink, "Add new requester link is visible");

		this.interfaceApi.hideAddNewRequesterBtns({}, 'newTicket');
		await settled();
		assert.notOk(NewTicket.hasAddNewRequesterLink, "Add new requester link is not visible after hiding through marketplace interface api");

		this.owner.destroy('service:marketplace-interface-api');
	});

	test('Verify form submit failure case - Blocked user cannot create ticket (400 Bad Request)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.BLOCKED_USER_FAILURE] }, 400);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(MOCK_ERRORS.BLOCKED_USER_FAILURE.message, {destroyOnClick: false, sticky: true, htmlSafe: true}),
			'Ticket creation failed with blocked user cannot create ticket error, as expected, with 400');
	});

	test('Verify form submit failure case - Contact of a different client used (400 Bad Request)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.CONTACT_OF_DIFFERENT_CLIENT_FAILURE] }, 400);

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(MOCK_ERRORS.CONTACT_OF_DIFFERENT_CLIENT_FAILURE.message, {destroyOnClick: false, sticky: true, htmlSafe: true}),
			'Ticket creation failed with contact of a different client used error, as expected, with 400');
	});

	test('Verify form submit failure case - Domain of another client used (400 Bad Request)', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		// Mocking the api to throw error
		this.server.post('/api/_/tickets', { errors: [MOCK_ERRORS.DOMAIN_MAPPED_TO_ANOTHER_CLIENT_FAILURE] }, 400);

		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput('abc@ab.com');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();

		assert.ok(dangerFlashSpy.calledOnceWithExactly(MOCK_ERRORS.DOMAIN_MAPPED_TO_ANOTHER_CLIENT_FAILURE.message, {destroyOnClick: false, sticky: true, htmlSafe: true}),
			'Ticket creation failed with domain of another client used error, as expected, with 400');
	});

	test('custom field with valid link, name starting with customFields., and workspaceId SHOULD have workspace_id appended', async function (assert) {
		assert.expect(4);
		loadDefaultFields();

		// Create a custom lookup field with workspaceId and a valid link
		const customLookupField = {
			id: 1001,
			label: "Custom Lookup Field",
			description: "",
			field_type: "custom_lookup",
			position: 102,
			required_for_closure: false,
			name: "cf_custom_lookup_test",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Custom Lookup Field",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			workspace_id: 555,
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6,
				link: "/lookup_choices?field_name=cf_custom_lookup_test&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupField]
		}));

		// Intercept lookup_choices API to verify workspace_id IS included
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field
		const fieldName = 'customFields.cf_custom_lookup_test';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id IS included in the API request URL for custom fields
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.ok(
			capturedRequestUrl.includes('workspace_id=555'),
			'workspace_id parameter SHOULD be included in lookup_choices API request for custom fields when field has workspaceId'
		);
		assert.ok(
			capturedRequestUrl.includes('field_name=cf_custom_lookup_test'),
			'Original query parameters are preserved in the link'
		);
	});

	test('field with valid link but no workspaceId should NOT have workspace_id appended', async function (assert) {
		assert.expect(3);
		loadDefaultFields();

		// Create a lookup field without workspaceId but with a valid link
		const lookupFieldWithoutWorkspace = {
			id: 1002,
			label: "Lookup Field Without Workspace",
			description: "",
			field_type: "custom_lookup",
			position: 103,
			required_for_closure: false,
			name: "lf_test_no_workspace",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Lookup Field Without Workspace",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			// No workspace_id property
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6,
				link: "/lookup_choices?field_name=lf_test_no_workspace&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, lookupFieldWithoutWorkspace]
		}));

		// Intercept lookup_choices API to verify workspace_id is NOT included
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the lookup field
		const fieldName = 'customFields.lf_test_no_workspace';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id is NOT included in the API request URL when workspaceId is missing
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.notOk(
			capturedRequestUrl.includes('workspace_id='),
			'workspace_id parameter should NOT be included in lookup_choices API request when field does not have workspaceId'
		);
	});

	test('MSP_ENV: belongs_to_workspace_id is used instead of workspace_id for user data source fields in MSP mode', async function (assert) {
		assert.expect(4);
		stubCurrentAccount({ msp: true });
		loadDefaultFields();

		// Create a custom lookup field with data_source: 5 (users) which is in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP
		// In MSP mode, this should use belongs_to_workspace_id instead of workspace_id
		const customLookupFieldWithUserDataSource = {
			id: 1003,
			label: "Custom Lookup Field - User Data Source",
			description: "",
			field_type: "custom_lookup",
			position: 104,
			required_for_closure: false,
			name: "lf_test_user_datasource",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Custom Lookup Field - User Data Source",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			workspace_id: 456,
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 5, // Users - in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP
				link: "/lookup_choices?field_name=lf_test_user_datasource&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupFieldWithUserDataSource]
		}));

		// Intercept lookup_choices API to verify belongs_to_workspace_id is used
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field
		const fieldName = 'customFields.lf_test_user_datasource';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify belongs_to_workspace_id is used in MSP mode for user data source
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.ok(
			capturedRequestUrl.includes('belongs_to_workspace_id=456'),
			'belongs_to_workspace_id parameter should be used in MSP mode for user data source fields'
		);
		assert.notOk(
			capturedRequestUrl.includes('&workspace_id=456'),
			'workspace_id parameter should NOT be used in MSP mode for user data source fields'
		);

	});

	test('MSP_ENV: workspace_id is used (not belongs_to_workspace_id) for non-user data source fields in MSP mode', async function (assert) {
		assert.expect(4);
		stubCurrentAccount({ msp: true });
		loadDefaultFields();

		// Create a custom lookup field with data_source: 6 (departments) which is NOT in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP
		// In MSP mode, this should still use workspace_id (not belongs_to_workspace_id)
		const customLookupFieldWithNonUserDataSource = {
			id: 1004,
			label: "Custom Lookup Field - Department Data Source",
			description: "",
			field_type: "custom_lookup",
			position: 105,
			required_for_closure: false,
			name: "lf_test_dept_datasource",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Custom Lookup Field - Department Data Source",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			choices: [],
			workspace_id: 789,
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6, // Departments - NOT in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP
				link: "/lookup_choices?field_name=lf_test_dept_datasource&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupFieldWithNonUserDataSource]
		}));

		// Intercept lookup_choices API to verify workspace_id is used
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field
		const fieldName = 'customFields.lf_test_dept_datasource';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id is used (not belongs_to_workspace_id) for non-user data source
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.ok(
			capturedRequestUrl.includes('workspace_id=789'),
			'workspace_id parameter should be used in MSP mode for non-user data source fields'
		);
		assert.notOk(
			capturedRequestUrl.includes('belongs_to_workspace_id=789'),
			'belongs_to_workspace_id parameter should NOT be used in MSP mode for non-user data source fields'
		);
	});

	test('MSP_ENV: workspace_id is NOT appended when workspaceId equals GLOBAL_WORKSPACE_DISPLAY_ID in MSP mode', async function (assert) {
		assert.expect(4);
		stubCurrentAccount({ msp: true });
		loadDefaultFields();

		// Create a custom lookup field with workspaceId = 1 (GLOBAL_WORKSPACE_DISPLAY_ID)
		// In MSP mode, this should NOT have workspace_id appended
		const customLookupFieldWithGlobalWorkspace = {
			id: 1005,
			label: "Custom Lookup Field - Global Workspace",
			description: "",
			field_type: "custom_lookup",
			position: 106,
			required_for_closure: false,
			name: "lf_test_global_workspace",
			default_field: false,
			required_for_agents: false,
			customers_can_edit: true,
			label_for_customers: "Custom Lookup Field - Global Workspace",
			required_for_customers: false,
			displayed_to_customers: true,
			belongs_to_section: false,
			workspace_id: 1, // GLOBAL_WORKSPACE_DISPLAY_ID
			choices: [],
			nested_fields: [],
			sections: [],
			displayed_to_agents: true,
			lookup_config: {
				data_source: 6,
				link: "/lookup_choices?field_name=lf_test_global_workspace&module=ticket"
			}
		};

		// Override the API endpoint to include the new field
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: [...defaultFormFields, customLookupFieldWithGlobalWorkspace]
		}));

		// Intercept lookup_choices API to verify workspace_id is NOT included
		let capturedRequestUrl = null;
		this.server.get('/lookup_choices', (schema, request) => {
			capturedRequestUrl = request.url;
			return {
				results: []
			};
		});

		await renderComponent();
		await settled();

		// Find and interact with the custom lookup field
		const fieldName = 'customFields.lf_test_global_workspace';
		const fieldSelector = `[data-test-field-name="${fieldName}"]`;
		const fieldElement = document.querySelector(fieldSelector);

		assert.ok(fieldElement, 'Custom lookup field is rendered');

		// Trigger the autocomplete to make an API call
		await clickTrigger(fieldSelector);
		await typeInSearch(fieldSelector, 'test');
		await settled();

		// Verify workspace_id is NOT included when workspaceId equals GLOBAL_WORKSPACE_DISPLAY_ID in MSP mode
		assert.ok(
			capturedRequestUrl,
			'lookup_choices API request was made'
		);
		assert.notOk(
			capturedRequestUrl.includes('workspace_id=1'),
			'workspace_id should NOT be included when workspaceId equals GLOBAL_WORKSPACE_DISPLAY_ID in MSP mode'
		);
		assert.notOk(
			capturedRequestUrl.includes('belongs_to_workspace_id=1'),
			'belongs_to_workspace_id should NOT be included when workspaceId equals GLOBAL_WORKSPACE_DISPLAY_ID in MSP mode'
		);
	});

});
