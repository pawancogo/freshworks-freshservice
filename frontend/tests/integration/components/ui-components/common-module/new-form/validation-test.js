import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, getContext } from '@ember/test-helpers';
import { camelize } from '@ember/string';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import faker from "faker";
import { MINI_PARA_MAX_CHAR, MINI_TEXT_MAX_CHAR } from 'freshservice/constants/tickets/common';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import nestedFormFields from 'freshservice/mirage/fixtures/nested-form-fields';
import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';

import { MODULE_URLS } from 'freshservice/utils/common';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import window, { setupWindowMock } from 'ember-window-mock';

const MOCK_DATA = {
	newTicket: {
		requesterId: 'support@freshservice.com',
		subject: 'Test Subject',
		description: 'Test Description',
		tags: 'Tag',
		attachment: 'new attachment.png',
		customText: 'Custom text',
		customParaValid: 'Custom Para valid text',
		customNumber : 9223372036854775807,
		customParaInvalid: faker.lorem.sentence(MINI_PARA_MAX_CHAR + 1),
		customTextInvalid: faker.lorem.sentence(MINI_TEXT_MAX_CHAR + 1)
	}
};

const MINI_PARA = {
    id: 100,
    label: "custom_para",
    field_type: "custom_paragraph",
    position: 100,
    name: "custom_para",
    default_field: false,
    choices: [],
    nested_fields: [],
    sections: [],
    field_options: {
        mini_para_field: true
    }
}

const renderComponent = async () => {
	await render(
		hbs`<UiComponents::CommonModule::NewForm @config={{this.config}} @buttonsTargetId="form-footer"/>`
	);

	await settled();
};

const loadFormFields = (meta, fields) => {
	let context = getContext();
	context.server.get('/api/_/ticket_form_fields', () => ({
				meta: meta,
				ticket_fields: fields
			}));
	}

module('Integration | Component | ui-components/common-module/new-form - Validations', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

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
			fieldConfig: NEW_TICKET_FILED_CONFIG,
			formTitle: 'fs.tickets.new_incident'
		});
	});

    hooks.beforeEach(async function() {
        this.server.loadFixtures('ticketFormFields');
		this.store = this.owner.lookup('service:store');
    });

	hooks.afterEach(async function() {
		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.owner.destroy('service:store');
    });

    test('Should throw default validation errors while saving, if mandatory fields are not set', async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 0;
			},
		}
			
		const requiredFields = this.server.db.ticketFormFields
			.filter((f) => f.required_for_agents)
			.map((f) => {
				return f.default_field ? camelize(f.name) : 'customFields.' + f.name;
			});

		await renderComponent();

		assert.expect(7);

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		/* Required field - 'description' not filled intentionally */
		await FormFields.selectSingle('source', '0');
		await FormFields.selectSingle('status', '0');
		await FormFields.selectSingle('urgency', '0');
		await FormFields.selectSingle('impact', '0');
		await FormFields.selectSingle('priority', '0');
		await FormFields.selectSingle('groupId', '0');
		await FormFields.selectSingle('responderId', '0');
		await FormFields.selectSingle('departmentId', '0');
		await FormFields.selectSingle('category', '0');
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newTicket.tags, '0');
		/* Required custom field - are not set intentionally - [custText, custDd1, msfCustMultiDd, custSecParentDd] */

		await NewTicket.addAttachment(MOCK_DATA.newTicket.attachment);
		assert.ok(NewTicket.hasAttachFiles, 'Has attachments in the form as expected');

		await NewTicket.save();

		assert.notOk(NewTicket.isFormValid, 'Form is not valid without filling required fields');
		assert.equal(NewTicket.validationFailedFields.length, 5, '5 fields are required and not filled');
		assert.ok(
			NewTicket.validationFailedFields.every((f) => requiredFields.includes(f)),
			`Required validation errors are thrown, as expected on [${NewTicket.validationFailedFields}]`
		);

		/* Fill all fields except section fields parent dropdown (mandate field) (4/5) */
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await NewTicket.save();

		assert.equal(NewTicket.validationFailedFields.length, 1, '4/5 required fields are filled');

		/* Fill section field parent dropdown -- `Second choice` -> has 1 required field in this section */
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.save();

		assert.equal(NewTicket.validationFailedFields.length, 1, 'Section 2 has 1 empty required field');

		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		assert.ok(NewTicket.isFormValid, 'Form is now valid after filling all required fields');
	});

	test('Check validation errors for section fields, while submitting the form (along with closure validations)', async function (assert) {
		const requiredFieldLabels = this.server.db.ticketFormFields
			.filter((f) => f.required_for_agents)
			.map((f) => f.label);

		const requiredForClosureFieldLabels = this.server.db.ticketFormFields
			.filter((f) => !f.required_for_agents && f.required_for_closure)
			.map((f) => f.label);

		const combinedRequiredFieldLabels = [...requiredFieldLabels,...requiredForClosureFieldLabels];

		await renderComponent();

		await NewTicket.save(); // Just a blank save !

		assert.notOk(NewTicket.isFormValid, 'Form is not valid without filling all the required fields');
		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9, '9 required fields are marked as required on empty form');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 - 2, '9 required fields, 7 have errors which excludes status and priority field which has default value set');

		/* Fill section field parent dropdown -- `Second choice` -> has 1 required field in this section */
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.save();

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9 + 1,
			'Section 2 has 1 empty required field. Now 10 required fields are empty in total'
		);

		// out of 10 reqired fields 3 fields(status, priority and parent section) has values
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 + 1 - 2 - 1,
			'Section 2 has 1 empty required field. Now 7 required fields are empty in total which excludes status, priority and parent section field'
		);

		/* Fill section field parent dropdown -- `First choice` --> has 4 required fields in this section */
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '1');
		await NewTicket.save();

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9 + 4,
			'Section 1 has 4 required empty fields. Now 13 required fields'
		);

		// out of 13 reqired fields 3 fields(status, priority and parent section) has values
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 + 4 - 2 - 1,
			'Section 1 has 4 required empty fields. Now 10 required fields are empty in total'
		);

		/* Set status as CLOSED (2-Resolved, 3-Closed) */
		await FormFields.selectSingle('status', '3');

		// 3 fields with `requiredForClosure=true` that are visible will join the list
		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 13 + 3, '16 required fields in total');

		// out of 16 required fields 3 fields(status, priority and parent section) has values,
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 13 + 3 - 3, '11 required fields are empty and has errors when status is closed');

		const doesVisibleMatchWithExpected =
			NewTicket.visibleRequiredFieldLabels.every((value) =>
				combinedRequiredFieldLabels.includes(value.replace(' *', ''))
			);
		assert.ok(doesVisibleMatchWithExpected, 'Visibly required fields match with required fields from data');

		/* Set status as OPEN (0-Open, 1-Pending) */
		await FormFields.selectSingle('status', '0');

		// 3 fields with `requiredForClosure=true` that were visible, will be marked as not required
		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 16 - 3, '13 required fields in total');
	});

	test('Check validation errors on form submit', async function (assert) {
		await renderComponent();

		await NewTicket.save(); // Just a blank save !

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9, '9 required fields are marked as required on empty form');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 - 2, '9 required fields, 7 have errors which excludes status and priority field which has default value set');
	});

	test('Closure fields validations', async function (assert) {
		await renderComponent();

		await NewTicket.save(); // Just a blank save !

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9, '9 required fields are marked as required on empty form with status open');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 - 2, '9 required fields, 7 have errors which excludes status and priority field which has default value set');

		/* Set status as CLOSED (2-Resolved, 3-Closed) */
		await FormFields.selectSingle('status', '3');

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 10, '10 required fields are marked as required on empty form with status closed');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 10 - 2, '10 required fields, 7 have errors which excludes status and priority field which has default value set');
	});

	test('Should be able apply validations after submit and new', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await NewTicket.save(); // Just a blank save !

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9, '9 required fields are marked as required on empty form');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 - 2, '9 required fields, 7 have errors which excludes status and priority field which has default value set');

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
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);

		await NewTicket.submitDropDown();
		await NewTicket.saveAndNew();
		assert.ok(successFlashSpy.calledOnce);

		await NewTicket.save(); // Just a blank save !

		assert.equal(NewTicket.visibleRequiredFieldLabels.length, 9, '9 required fields are marked as required on empty form');
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 9 - 2, '9 required fields, 7 have errors which excludes status and priority field which has default value set');
	});

	test('Should throw validation errors if nested fields required for agents are not filled', async function (assert) {
		// nestedFormFields contains only default fields + nested fields and only nested fields are marked as required for agents
		loadFormFields(null, nestedFormFields);
		await renderComponent();

		await NewTicket.save(); // Just a blank save !

		// 1 default nested field and 1 custom nested field are marked as required for agents
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, '2 required fields are marked as required on empty form');
	});

	test('Should be able to validate and save form when user selects the data for nested fields such that only first level has choices', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		// nestedFormFields contains only default fields + nested fields and only nested fields are marked as required for agents
		loadFormFields(null, nestedFormFields);

		await renderComponent();

		await NewTicket.save();

		// 1 default nested field and 1 custom nested field are marked as required for agents
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are not valid');

		await FormFields.selectSingle('customFields.nested_level1', '3');
		await FormFields.selectSingle('category', '3');
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();

		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 0, 'custom nested field and default nested field are valid');
		assert.ok(successFlashSpy.calledOnce);
	});

    test('Should throw an error while validate CC email count exceeds', async function(assert) {
		const maxEmailCount = 1;

		loadFormFields({
			visible_type_field: 'true',
			max_email_count: maxEmailCount
		}, defaultFormFields);

		await renderComponent();

		await NewTicket.addCCBtn();

		await NewTicket.fillAddCCInput('cc_email1@gmail.com');
		await NewTicket.addCCEmail();
		await NewTicket.fillAddCCInput('cc_email2@gmail.com');
		await NewTicket.addCCEmail();

		await NewTicket.save();

		assert.equal(NewTicket.fillAddCCInput.length, 2);
		assert.ok(NewTicket.fillAddCCInput.length > maxEmailCount, 'Only maximum of 1 ccEmails are allowed');
		assert.equal(NewTicket.addCCValidationErrorText, this.intl.t('fs.validation.custom_array_length_validation.max_total_length', { max_total_length: 0, attr_name: 'ccEmails' }));
	});

    test('Should be able to validate and save form when user selects the data for nested fields such that only first and second level has choices', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		// nestedFormFields contains only default fields + nested fields and only nested fields are marked as required for agents
		loadFormFields(null, nestedFormFields);
		await renderComponent();

		await NewTicket.save();

		// 1 default nested field and 1 custom nested field are marked as required for agents
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are not valid');

		await FormFields.selectSingle('customFields.nested_level1', '2');
		await FormFields.selectSingle('category', '2');

		await NewTicket.save();
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are still not valid');

		await FormFields.selectSingle('customFields.nested_level2', '1');
		await FormFields.selectSingle('subCategory', '1');
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();

		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 0, 'custom nested field and default nested field are valid');
		assert.ok(successFlashSpy.calledOnce);
	});

	test('Should be able to validate and save form when user selects the data for nested fields such that all levels has choices', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		// nestedFormFields contains only default fields + nested fields and only nested fields are marked as required for agents
		loadFormFields(null, nestedFormFields);
		await renderComponent();

		await NewTicket.save();

		// 1 default nested field and 1 custom nested field are marked as required for agents
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are not valid');

		await FormFields.selectSingle('customFields.nested_level1', '1');
		await FormFields.selectSingle('category', '1');

		await NewTicket.save();
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are still not valid');

		await FormFields.selectSingle('customFields.nested_level2', '1');
		await FormFields.selectSingle('subCategory', '1');

		await NewTicket.save();
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 2, 'custom nested field and default nested field are still not valid');

		await FormFields.selectSingle('customFields.nested_level3', '1');
		await FormFields.selectSingle('itemCategory', '1');
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);

		await NewTicket.save();
		assert.equal(NewTicket.visibleRequiredFieldErrors.length, 0, 'custom nested field and default nested field are valid');
		assert.ok(successFlashSpy.calledOnce);
	});

	test('Should validate the content length for mini paragraphs', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		// nestedFormFields contains only default fields + nested fields and only nested fields are marked as required for agents
		loadFormFields(null, [...defaultFormFields, MINI_PARA]);
		await renderComponent();

		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await NewTicket.fillCustomParaField(MOCK_DATA.newTicket.customParaInvalid);

		await NewTicket.save();

		assert.ok(NewTicket.hasCustomParaError, 'Error thrown if the char count is greater than 3000');

		await NewTicket.fillCustomParaField(MOCK_DATA.newTicket.customParaValid);

		await NewTicket.save();

		assert.ok(successFlashSpy.calledOnce, 'Ticket submitted successfully');
	});

	test('Should show validation error for custom text field and section field when entering more than 255 characters', async function (assert){
		await renderComponent();

		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customTextInvalid);

		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customTextInvalid);
		await NewTicket.save();
		assert.ok(NewTicket.hasCustomTextError, 'Error thrown if the char count is greater than 255');
		assert.ok(NewTicket.hasCustomSection2TextError, 'Error thrown if the char count is greater than 255');

	});

	test('Should not be able to save the form without requester data', async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 0;
			},
		}
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput('');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await FormFields.selectSingle('status', '0');
		await FormFields.selectSingle('priority', '0');
		await NewTicket.fillCustomTextField(MOCK_DATA.newTicket.customText);
		await FormFields.selectSingle('customFields.cust_dd_1', '1');
		await FormFields.selectSingle('customFields.msf_cust_multi_dd', '1');
		await FormFields.selectSingle('customFields.cust_sec_parent_dd', '2');
		await NewTicket.fillCustomSection2TextField(MOCK_DATA.newTicket.customText);
		await FormFields.autocompleteSelectMultiple('tags', MOCK_DATA.newTicket.tags, '0');

		await NewTicket.save();

		assert.notOk(successFlashSpy.calledOnce, 'Ticket is not created');

		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');
		await NewTicket.save();

		assert.ok(successFlashSpy.calledOnce);
	});


	test('Should throw validation errors while saving, if number fields are more than 19 digits', async function (assert) {
		await renderComponent();

		await NewTicket.fillCustomNumberField(MOCK_DATA.newTicket.customNumber + '1');

		await NewTicket.save();
		assert.notOk(NewTicket.isFormValid, 'Error thrown if the digits count is greater than 19 numbers');
	});

});
