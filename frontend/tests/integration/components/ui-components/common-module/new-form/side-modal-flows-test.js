import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, getContext, settled } from '@ember/test-helpers';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupMirage } from 'ember-cli-mirage/test-support';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';

import templatesList from 'freshservice/mirage/fixtures/ticket-templates';
import tickets from 'freshservice/mirage/fixtures/tickets';
import requesters from 'freshservice/mirage/fixtures/requesters';
import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';

import { MODULE_URLS } from 'freshservice/utils/common';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP,
    RENDER_TYPES
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';

const hasAllTypesOfFields = (assert) => {
	let assertions = [...NewTicket.allTypesOfFields.default, ...NewTicket.allTypesOfFields.custom, NewTicket.allTypesOfFields.additional];
	assertions.forEach((assertion) => assert.ok(assertion))
	assert.ok(NewTicket.customContentFields.length > 0);
};

const assertAllFieldValues = async (assert, assertionMessage) => {
	const statusField = await FormFields.getDataForField('status', true);
	const urgencyField = await FormFields.getDataForField('urgency', true);
	const sourceField = await FormFields.getDataForField('source', true);
	const impactField = await FormFields.getDataForField('impact', true);
	const priorityField = await FormFields.getDataForField('priority', true);
	const categoryField = await FormFields.getDataForField('category', true);
	const subCategoryField = await FormFields.getDataForField('subCategory', true);
	const itemCategoryField = await FormFields.getDataForField('itemCategory', true);
	const custSecParentDd2 = await FormFields.getDataForField('customFields.cust_sec_parent_dd_2', true);
	const custSecParentDd = await FormFields.getDataForField('customFields.cust_sec_parent_dd', true);

	assert.equal(statusField.selected, 'Open', '[Status] field is ' + assertionMessage);
	assert.equal(urgencyField.selected, null, '[Urgency] field is ' + assertionMessage);
	assert.equal(sourceField.selected, 'Phone', '[Source] field is ' + assertionMessage);
	assert.equal(impactField.selected, null, '[Impact] field is ' + assertionMessage);
	assert.equal(priorityField.selected, 'Low', '[Priority] field is ' + assertionMessage);
	assert.equal(NewTicket.descriptionContent, 'Test description', '[Description] field is ' + assertionMessage);
	assert.equal(categoryField.selected, 'Hardware', '[Category] field is ' + assertionMessage);
	assert.equal(subCategoryField.selected, 'Computer', '[Sub category] field is ' + assertionMessage);
	assert.equal(itemCategoryField.selected, 'Mac', '[Item category] field is ' + assertionMessage);

	assert.equal(NewTicket.customTextFieldContent, 'Custom Text', '[Custom Text Field] field is ' + assertionMessage);
	assert.equal(NewTicket.customParaFieldContent, 'Custom Para', '[Custom Para Field] field is ' + assertionMessage);
	assert.equal(NewTicket.customCheckboxFieldValue, true, '[Custom Checkbox Field] field is ' + assertionMessage);

	assert.equal(custSecParentDd2.selected, 'First Choice', '[Section field parent dropdown 2] field is ' + assertionMessage);
	assert.equal(NewTicket.section3TextField1Content, 'Sec 3 Text 1', '[Section field 3 Text Field] field is ' + assertionMessage);
	assert.equal(NewTicket.section3ParaField1Content, 'Sec 3 Para 1', '[Section field 3 Para Field] field is ' + assertionMessage);
	assert.equal(NewTicket.section3CheckboxFieldValue, true, '[Section field 3 Checkbox] field is ' + assertionMessage);
	assert.equal(NewTicket.section3NumberFieldValue, 3, '[Section field 3 Number] field is ' + assertionMessage);

	assert.equal(custSecParentDd.selected, 'Second Choice', '[Section field parent dropdown] field is ' + assertionMessage);
	assert.equal(NewTicket.section2TextField1Content, 'Sec 2 Text 1', '[Section field 2 Text Field] field is ' + assertionMessage);
};

const getTicketObject = async function(ticketPayload = {}) {
	let context = getContext();
	let ticketModel = await run(() => {
		if (ticketPayload.id) {
			context.store.pushPayload({'ticket': ticketPayload});
			return context.store.peekRecord('ticket', ticketPayload.id);
		} else {
			return context.store.createRecord('ticket', ticketPayload);
		}
	});
	return ticketModel;
};

const renderComponent = async (renderType, parentTicket) => {
	let context = getContext();
	context.set('renderType', renderType);
	context.set('parentTicket', parentTicket);
	await render(
		hbs`
		<UiComponents::UiModal
			@toggleModal        = {{true}}
			@closeOnEscape      = {{false}}
			@showSubmit         = {{false}}
			@showCancel			= {{false}}
			@defaultModal       = {{false}}
			@cancelConfirmation = {{false}}
			@sideModalDirection = 'right'
			@closeOnOutsideClick= {{false}}>
			<UiComponents::CommonModule::NewForm
				@config={{this.config}}
				@buttonsTargetId="form-footer"
				@renderType = {{this.renderType}}
				@parentTicket = {{this.parentTicket}}
				@saveCallback = {{this.saveCallback}}
				@cancelCallback = {{this.cancelCallback}}/>
			<div id='form-footer' class='form-footer'></div>
		</UiComponents::UiModal>
		`
	);

	await settled();
};

const SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS = 'Test ticket (With all custom fields set)';

const MOCK_DATA = {
	newTicket: {
		requesterId: 'support@freshservice.com',
		tags: 'Tag',
	}
};

const MOCK_ERRORS = {
	CLOSURE_RULES_FAILURE: {
		code: "violated_closure_rules",
		description: {
			'check_ticket_time_tracker': 'A time entry should be added',
		},
		message: "Closure rules violated"
	}
}

const loadDefaultFields = () => {
	let context = getContext();
	context.server.get('/api/_/ticket_form_fields', () => ({
		ticket_fields: defaultFormFields
	}));
}

module('Integration | Component | ui-components/common-module/new-form - Side Modal Flows', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		const enabledFeatures = {
			temp_features: [],
			features: ['form_templates']
		};
		stubCurrentAccount(enabledFeatures);
		stubRouter();

		this.set('config', {
			module: MODULE_CONFIG.module,
			excludedFields: TICKET_EXCLUDED_FIELDS,
			defaultSelectedOptions: TICKET_DEFAULT_SELECTED_OPTIONS,
			listView: 'tickets.view',
			detailsView: MODULE_URLS.tickets,
			fieldsMap: NEW_TICKET_FIELDS_MAP,
			fieldConfig: NEW_TICKET_FILED_CONFIG
		});

		this.set('saveCallback', sinon.spy());
		this.set('cancelCallback', sinon.spy());
	});

    hooks.beforeEach(async function() {
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures('ticketFormFields');
    });

	hooks.afterEach(async function() {
		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.owner.destroy('service:store');
	});

    test('Should show all fields when new form is rendered as side modal', async function (assert) {
		await renderComponent(RENDER_TYPES.sideModal);
		hasAllTypesOfFields(assert);
	});

	test('Should not show copy parent option when rendered as side modal', async function (assert) {
		loadDefaultFields();
		await renderComponent(RENDER_TYPES.sideModal);
		assert.notOk(NewTicket.hasCopyParentTicketDetails);
	});

	test('Should show copy parent option when rendered as side modal for child ticket association flow', async function (assert) {
		loadDefaultFields();
		let parentTicket = await getTicketObject();
		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		assert.ok(NewTicket.hasCopyParentTicketDetails);
	});

	test('Should copy from parent ticket when capture from parent is selected in child-ticket-association-flow and reset the form data when capture from parent is unchecked', async function (assert) {
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);

		await run(() => this.store.pushPayload({'ticket': ticketWithAllTypesOfField}));

		const id = ticketWithAllTypesOfField.id;
		const parentTicket = this.store.peekRecord('ticket', id);
		parentTicket.customFields = ticketWithAllTypesOfField.custom_fields;
		// this is added to fix primary/secondary email bug
		parentTicket.fromEmail = requesters[0].email;
		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		await assertAllFieldValues(assert, 'copied from parent ticket');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newTicket.tags, '0');

		let responderId1 = await FormFields.getDataForField('responderId', true);


		let tagsField = await FormFields.getDataForField('tags', true);
		let requesterField = await FormFields.getDataForField('requesterId', true);
		assert.equal(requesterField.selected, requesters[0].details, '[Requester] field is copied from parent ticket');
		assert.equal(tagsField.selected, MOCK_DATA.newTicket.tags, '[Tags] field is copied from parent ticket');

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		// Checking for form resets
		let statusField = await FormFields.getDataForField('status', true);
		let urgencyField = await FormFields.getDataForField('urgency', true);
		let sourceField = await FormFields.getDataForField('source', true);
		let impactField = await FormFields.getDataForField('impact', true);
		let priorityField = await FormFields.getDataForField('priority', true);
		requesterField = await FormFields.getDataForField('requesterId', true);
		tagsField = await FormFields.getDataForField('tags', true);
		responderId1 = await FormFields.getDataForField('responderId', true);

		assert.equal(statusField.selected, 'Open', "[Status] field is selected with default value");
		assert.equal(requesterField.selected, null, '[Requester] field is reset');
		assert.equal(urgencyField.selected, 'Low', "[Urgency] field is selected with default value");
		assert.equal(sourceField.selected, 'Phone', "[Source] field is selected with default value");
		assert.equal(impactField.selected, 'Low', "[Impact] field is selected with default value");
		assert.equal(priorityField.selected, 'Low', "[Priority] field is selected with default value");
		assert.equal(tagsField.selected, null, "[Tags] field is selected with default value");
		assert.equal(responderId1.selected, null, '[Agent] field is selected with default value');
	});

	test('Should call save callback once ticket is created in side modal flow', async function (assert) {
		loadDefaultFields();
		await renderComponent(RENDER_TYPES.sideModal);

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await FormFields.selectSingle('template', '0'); // Template has custom fields + section fields
		await settled();

		await NewTicket.save();

		const newEntityId = A(this.server.db.tickets).lastObject.id;
		const newEntityCreated = this.store.peekRecord(this.config.module, newEntityId);
		assert.ok(this.saveCallback.calledWith(newEntityCreated), 'Ticket is created and save callback is called');
	});

	test('Should call save callback once ticket is created in side modal flow(childTicketAssociationFlow)', async function (assert) {
		loadDefaultFields();
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);
		let parentTicket = await getTicketObject(ticketWithAllTypesOfField);

		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		await NewTicket.save();

		assert.ok(this.saveCallback.calledOnce, 'Ticket is created and save callback is called');
	});

	test('Should call cancel callback once ticket is cancelled in side modal flow', async function (assert) {
		loadDefaultFields();
		await renderComponent(RENDER_TYPES.sideModal);

		await NewTicket.cancel();
		// await NewTicket.cancelConfirmationSubmit();
		assert.ok(this.cancelCallback.calledOnce, 'Ticket is created and cancel callback is called');
	});

	test('Should reset template when capture from parent is selected in child ticket association flow', async function (assert) {
		loadDefaultFields();
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);
		let parentTicket = await getTicketObject(ticketWithAllTypesOfField);

		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await FormFields.selectSingle('template', '0');
		await settled();

		let templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, templatesList[0].name, '[Template] field is selected with first option value');

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		templateField = await FormFields.getDataForField('template', true);
		assert.equal(templateField.selected, null, '[Template] field is cleared when capture from parent is checked');
	});

	test('Should throw generic error for closure rule in child ticket', async function (assert) {
		loadDefaultFields();
		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.post('/api/_/tickets/create_child_ticket', { errors: [MOCK_ERRORS.CLOSURE_RULES_FAILURE] }, 400);

		let parentTicket = await getTicketObject();
		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);
		await NewTicket.save();
		assert.ok(dangerFlashSpy.calledOnce, 'Ticket creation failed with closure rules error, as expected, with 400');
	});

	test('Should have recent templates option in side modal flow', async function (assert) {
		loadDefaultFields();
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);
		let parentTicket = await getTicketObject(ticketWithAllTypesOfField);

		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await FormFields.selectSingle('template', '0');
		await NewTicket.save();

		await renderComponent(RENDER_TYPES.sideModal);
		assert.ok(NewTicket.hasRecentTemplates);
	});

	test('Abort ticket creation if rendered as side modal', async function (assert) {
		loadDefaultFields();
		let parentTicket = await getTicketObject();
		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);
		await NewTicket.addNewRequesterLink();
		await NewTicket.closeAction()
		assert.ok(true);
	});

	test('Should copy from parent ticket when capture from parent is selected in child-ticket-association-flow with type as Service Request along with CC Emails', async function (assert) {
		const TEST_ACCOUNT = {
			features: ['cmdb']
		};
		stubCurrentAccount(TEST_ACCOUNT);
		const currentUser = {
			privileges: ['view_ci']
		};
		stubCurrentUser(currentUser);
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);

		ticketWithAllTypesOfField.cc_emails = [
			"Andrea <andrea@freshservice.com>",
			"Admin freshbugs <admin@freshbugs.com>"
		];
		ticketWithAllTypesOfField.type = 'Service Request';

		await run(() => this.store.pushPayload({'ticket': ticketWithAllTypesOfField}));

		const id = ticketWithAllTypesOfField.id;
		const parentTicket = this.store.peekRecord('ticket', id);
		parentTicket.customFields = ticketWithAllTypesOfField.custom_fields;
		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		await assertAllFieldValues(assert, 'copied from parent ticket');

	});

	test('Should render template when capture from parent is selected in child ticket association flow with parent type as Alert', async function (assert) {
		loadDefaultFields();
		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);
		ticketWithAllTypesOfField.type = 'Alert';
		ticketWithAllTypesOfField.source = 14;

		let parentTicket = await getTicketObject(ticketWithAllTypesOfField);

		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await FormFields.selectSingle('template', '1');
		await settled();
		await NewTicket.save();

		assert.ok(this.saveCallback.calledOnce, 'Ticket is created and save callback is called');
	});

	test('Should copy values from parent ticket when field state is changed from hidden to show via BR and capture details from parent ticket is checked', async function (assert) {
		const enabledFeatures = {
			temp_features: [],
			features: ['business_rules']
		};
		stubCurrentAccount(enabledFeatures);

		this.server.get('/api/_/ws/2/business_rules', () => ({
			"business_rules":[
				 {
						"id":2,
						"created_at":"2023-03-13T13:17:30+05:30",
						"updated_at":"2023-03-28T22:05:21+05:30",
						"name":"Hide Nested Field and Section field",
						"module_type":"ticket",
						"item_id":null,
						"user_type":"agent",
						"form_type":"new_form",
						"state":"active",
						"rule_type":"client_side",
						"description":"",
						"condition_data":{
							 "all":[
									{
										 "name":"subject",
										 "value":"hide", // Pending
										 "operator":"is",
										 "evaluate_on":"ticket"
									}
							 ]
						},
						"action_data":{
							 "action":[
									{
										 "name":[
												"customFields.cust_dep_l1",
												"customFields.cust_sec_parent_dd"
										 ],
										 "property":"hide"
									}
							 ]
						},
						"is_reversible":true,
						"is_validation":false
				 }
			]
		}));

		const ticketWithAllTypesOfField = A(tickets).findBy('subject', SUBJECT_OF_TICKET_WITH_ALL_CUSTOM_FIELDS);

		let parentTicket = await getTicketObject(ticketWithAllTypesOfField);
		parentTicket.customFields = ticketWithAllTypesOfField.custom_fields;

		await renderComponent(RENDER_TYPES.childTicketAssociationFlow, parentTicket);

		await NewTicket.toggleCopyParentTktDetailsCheckbox();
		await settled();

		let assertFields = async (isHidden, assertionMessage) => {
			if (isHidden) {
				// Section Field assertions
				let custSecParentDd = await FormFields.getDataForField('customFields.cust_sec_parent_dd', true);

				assert.equal(custSecParentDd.selected, null, '[Section field parent dropdown] field is set null as the field is hidden - ' + assertionMessage);
				assert.dom('[data-test-field-name="customFields.cust_sec_parent_dd"]').isNotVisible();

				assert.dom('[data-test-field-name="customFields.sec_2_text_1"').doesNotExist();

				// Nested Field Assertions
				assert.dom('[data-test-field-name="customFields.cust_dep_l1"]').isNotVisible();
				assert.dom('[data-test-field-name="customFields.cust_dep_l1"] .ember-basic-dropdown').hasText('--');
			} else {
				let custSecParentDd = await FormFields.getDataForField('customFields.cust_sec_parent_dd', true);

				assert.dom('[data-test-field-name="customFields.cust_sec_parent_dd"]').isVisible();
				assert.equal(custSecParentDd.selected, 'Second Choice', '[Section field parent dropdown] field has value copied from parent ticket - ', + assertionMessage);

				// Child field inside the selected section dropdown container
				assert.equal(NewTicket.section2TextField1Content, 'Sec 2 Text 1', '[Section field 2 Text Field] field is has value copied from parent ticket - ', + assertionMessage);

				// Nested Field Assertions
				assert.dom('[data-test-field-name="customFields.cust_dep_l1"]').isVisible();
				assert.dom('[data-test-field-name="customFields.cust_dep_l1"] .ember-basic-dropdown').hasText(parentTicket.get('customFields.cust_dep_l1'));
				assert.dom('[data-test-field-name="customFields.cust_dep_l2"] .ember-basic-dropdown').hasText(parentTicket.get('customFields.cust_dep_l2'));
				assert.dom('[data-test-field-name="customFields.cust_dep_l3"] .ember-basic-dropdown').hasText(parentTicket.get('customFields.cust_dep_l3'));
			}
		}

		// Intial state where values are copied from parent ticket
		await assertFields(false, 'Initial state where BR condition is not matched');

		// Hide Field by triggering BR
		await NewTicket.fillSubject('hide');
		await assertFields(true, 'Fields are hidden as BR condition is matchedHidden via BR');

		// Fields are shown back as BR condition is not met and values are copied from parent ticket
		await NewTicket.fillSubject('show');
		await assertFields(false, 'Fields are shown as BR condition is not matched');
	});
});
