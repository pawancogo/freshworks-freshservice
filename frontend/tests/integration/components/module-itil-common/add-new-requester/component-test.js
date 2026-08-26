import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from "@ember/object";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import workspaceField from 'freshservice/mirage/constants/workspace-field';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import autoCompleteDepartments from 'freshservice/mirage/fixtures/autocomplete-departments';
import workspaces from 'freshservice/mirage/fixtures/workspaces';
import window, { setupWindowMock } from 'ember-window-mock';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import Service from '@ember/service';
import { A } from '@ember/array';

class MockModuleFieldsService extends Service {
	ticketFormFields = A([...ticketFormFields]);

	getFormField(fieldName) {
		return this.ticketFormFields.find((f) => f.name === fieldName);
	}
}

const TEST_ACCOUNT = { isFreshidV2Account: true };

const MOCK_DATA = {
	requester: {
		name: 'new_requester',
		lastName: 'last_name',
		email: 'new_requester@gmail.com',
		mobile: '+91 984442 93212'
	},
	ticket: {
		workspaceId: 8,
		name: 'Test Ticket',
		description: 'Test Ticket Description',
	},
	errors: {
		firstName: 'This field can\'t be blank',
		otherFields: 'Please fill at least 1 of these fields.'
	},
	existingRequester1: {
		email: 'Test@yopmail.com'
	},
	existingRequester2: {
		email: 'Jerry@yopmail.com',
		name: 'Jerry'
	},
	existingRequester3: {
		email: 'AliasTest@yopmail.com',
		name: 'Alias Test'
	}
};


module('Integration | Component | module-itil-common/add-new-requester', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('requesters');
		await this.store.findAll('workspace');
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: () => 2
		};

		// Since the actual parent is supposed to do prerequisite-invoke of `this.moduleFieldsService.fetchModuleFields.perform()`,
		// mocking the service and data, just for the sake of testing this component
		this.owner.register('service:module-fields', MockModuleFieldsService);

		setProperties(this, {
			requester: {},
			ticket: MOCK_DATA.ticket,
			onRequesterSubmit: (data) => {
				this.requester = data;
			}
		});
	});

	//V0 endpoint
	test('Should create new requester in V0 endpoint', async function (assert) {
		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		assert.ok(document.querySelector('.add-new-requester-modal'));

		assert.notOk(NewTicket.requesterMobilePhone); // mobile field is not present in V0

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.requester.name);

		await NewTicket.fillRequesterModalLastName(MOCK_DATA.requester.lastName);

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.requester.email);

		await NewTicket.requesterModalCreateButton();

		let isExpected = (this.requester.firstName === MOCK_DATA.requester.name)
			&& (this.requester.primaryEmail === MOCK_DATA.requester.email)
			&& (this.requester.lastName === MOCK_DATA.requester.lastName);

		assert.ok(isExpected, "Expected Requester was created");
	});

	//V0 endpoint
	test('Should throws error when one of these fields email, mobile field are not submitted in V0', async function (assert) {
		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}/>`);

		await NewTicket.requesterModalCreateButton();

	 // checking firstName field
		let errorField = document.querySelector('[data-test-field-name="firstName"] .form-field--errors').innerText;

		assert.equal(errorField, MOCK_DATA.errors.firstName);

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.requester.name);

		errorField = document.querySelector('[data-test-field-name="firstName"] .form-field--errors').innerText;

		assert.equal(errorField, "");

		// checking other fields
		errorField = document.querySelector('[data-test-field-name="primaryEmail"] .form-field--errors').innerText;

		assert.equal(errorField, this.intl.t('fs.validation.fill_atleast_one_field'));

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.requester.email);

		errorField = document.querySelector('[data-test-field-name="primaryEmail"] .form-field--errors').innerText;

		assert.equal(errorField, "");
	});

	//V2 endpoint
	test('Should create new requester in V2 endpoint ', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		assert.ok(NewTicket.requesterMobilePhone);

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.requester.name);

		await NewTicket.fillRequesterMobilePhone(MOCK_DATA.requester.mobile);

		await NewTicket.requesterModalCreateButton();

		let isExpected = (this.requester.firstName === MOCK_DATA.requester.name) && (this.requester.mobile === MOCK_DATA.requester.mobile);

		assert.ok(isExpected, "Expected Requester was created");
	});

	//V2 endpoint
	test('Should throws error when one of these fields email, mobile, work phone field are not submitted in V2', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		await NewTicket.requesterModalCreateButton();

		// checking firstName field
		let errorField = document.querySelector('[data-test-field-name="firstName"] .form-field--errors').innerText;

		assert.equal(errorField, MOCK_DATA.errors.firstName);

		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.requester.name);

		errorField = document.querySelector('[data-test-field-name="firstName"] .form-field--errors').innerText;

		assert.equal(errorField, "");

		// checking other fields
		errorField = document.querySelector('[data-test-field-name="mobile"] .form-field--errors').innerText;

		assert.equal(errorField, this.intl.t('fs.validation.fill_atleast_one_field'));

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.requester.mobile);

		errorField = document.querySelector('[data-test-field-name="mobile"] .form-field--errors').innerText;

		assert.equal(errorField, "");
	});

	test('should be able select department field when rendered as auto complete field', async function (assert) {
		const accountWithDepartmentSearchEnabled = {
			...TEST_ACCOUNT,
			features: ['department_search'],
		};
		stubCurrentAccount(accountWithDepartmentSearchEnabled);

		await render(hbs`<ModuleItilCommon::AddNewRequester @showCreateRequesterModal={{true}}
  @onNewRequesterSubmit={{this.onRequesterSubmit}} />`);

		const department = autoCompleteDepartments.departments[0];

		await FormFields.autocompleteSelectMultiple('departmentId', department.value, '0');

		let departmentField = await FormFields.getDataForField('departmentId', true);

		assert.equal(departmentField.selected, department.value, '[Department] field is selected');
	});

	//V2 endpoint
	test('V2 account - Trying to create a new requester with email id already present in account, throws error and disables all fields including create submit button in the form', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.existingRequester1.email);

		const warningBanner = document.querySelector('.ember-alert-warning');
		assert.ok(warningBanner, 'User is already exists message shown');
		assert.ok(NewTicket.requesterModalFirstNameDisabled, 'First name field disabled');
		assert.ok(NewTicket.requesterMobilePhoneDisabled, 'mobile field disabled');
		assert.equal(NewTicket.requesterModalDeptDisabled, 'true', 'Department field disabled');
		assert.ok(NewTicket.requesterModalCreateButtonDisabled, 'Create button disabled');
	});

	//V2 endpoint
	test('V2 account - Trying to create a new requester with email id already present at org level throws error and disables all fields except department field & create submit button in the form', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.existingRequester2.email);

		const infoBanner = document.querySelector('.ember-alert-info');
		assert.ok(infoBanner, 'User is already exists message shown');
		assert.ok(NewTicket.requesterModalFirstNameDisabled, 'First name field disabled');
		assert.ok(NewTicket.requesterMobilePhoneDisabled, 'mobile field disabled');
		assert.notEqual(NewTicket.requesterModalDeptDisabled, 'true', 'Department field not disabled');
		assert.notOk(NewTicket.requesterModalCreateButtonDisabled, 'Create button not disabled');
	});

	//V0 endpoint
	test('V0 account - Trying to create a new requester with email id already present in account, throws errors when we try to submit the form', async function (assert) {
		await render(hbs`<ModuleItilCommon::AddNewRequester
		@showCreateRequesterModal = {{true}}
		@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.existingRequester2.email);
		await NewTicket.fillRequesterModalFirstName(MOCK_DATA.existingRequester2.name);
		await NewTicket.requesterModalCreateButton();

		const warningBanner = document.querySelector('.ember-alert-warning');
		assert.ok(warningBanner, 'User is already exists message shown');
	});

	test('User Alias already taken', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<ModuleItilCommon::AddNewRequester
			@showCreateRequesterModal = {{true}}
			@onNewRequesterSubmit			= {{this.onRequesterSubmit}}  />`);

		await NewTicket.fillRequesterModalEmail(MOCK_DATA.existingRequester3.email);

		assert.ok(NewTicket.requesterModalFirstNameDisabled, 'First name field disabled');
		assert.ok(NewTicket.requesterMobilePhoneDisabled, 'mobile field disabled');
	});

	test('MSP_ENV: User Alias already taken', async function (assert) {
		class MSPMockModuleFieldsService extends MockModuleFieldsService {
			ticketFormFields = A([...ticketFormFields, workspaceField]);
		}
		this.owner.register('service:module-fields', MSPMockModuleFieldsService);
		await render(hbs`<ModuleItilCommon::AddNewRequester
			@showCreateRequesterModal 	= {{true}}
			@module						='ticket'
			@onNewRequesterSubmit		= {{this.onRequesterSubmit}}
			@parentModel				= {{this.ticket}}  />`);


		assert.ok(NewTicket.hasWorkspaceSelection, 'Has workspace selection');
		assert.equal(NewTicket.workspaceSelectionDisabled, 'true', 'workspace field disabled');
	});

	test('MSP_ENV: should be able select department field when rendered as auto complete field', async function (assert) {
		const accountWithDepartmentSearchEnabled = {
			...TEST_ACCOUNT,
			features: ['department_search'],
		};
		stubCurrentAccount(accountWithDepartmentSearchEnabled);

		await render(hbs`<ModuleItilCommon::AddNewRequester
			@showCreateRequesterModal={{true}}
			@onNewRequesterSubmit={{this.onRequesterSubmit}}
		/>`);

		const department = autoCompleteDepartments.departments[0];

		await FormFields.autocompleteSelectMultiple('departmentId', department.value, '0');

		let departmentField = await FormFields.getDataForField('departmentId', true);

		assert.equal(departmentField.selected, department.value, '[Department] field is selected');
	});

	test('MSP_ENV: should be able select workspace field when rendered as auto complete field', async function (assert) {
		const accountWithDepartmentSearchEnabled = {
			...TEST_ACCOUNT,
			features: ['department_search'],
		};
		stubCurrentAccount(accountWithDepartmentSearchEnabled);

		await render(hbs`<ModuleItilCommon::AddNewRequester
			@showCreateRequesterModal={{true}}
			@onNewRequesterSubmit={{this.onRequesterSubmit}}
		/>`);

		const workspace = workspaces[0];

		await FormFields.autocompleteSelectMultiple('workspaceId', workspace.name, '0');
		let workspaceField = await FormFields.getDataForField('workspaceId', true);
		assert.ok(workspaceField.selected.includes(workspace.name), '[Workspace] field is selected');
  });
  
	test('MSP_ENV: Trying to create a new requester with email domain of another client, throws an error', async function (assert) {
		class MSPMockModuleFieldsService extends MockModuleFieldsService {
			ticketFormFields = A([...ticketFormFields, workspaceField]);
		}
		this.owner.register('service:module-fields', MSPMockModuleFieldsService);
		stubCurrentAccount(TEST_ACCOUNT);
		const errorFlash = spyFlashMessage('danger');
		const errorMessage = 'Cannot create a contact with email domain belonging to another Client (Amazon)';
		const ERROR_RES = {
            'description': 'Validation failed',
            'errors': [{
                'field': 'primary_email',
                'message': errorMessage,
                'code': 'email_domain_mapped_to_another_client'
            }]
        };
		this.server.post('/api/_/requesters', () => (ERROR_RES), 400);

		await render(hbs`<ModuleItilCommon::AddNewRequester
			@showCreateRequesterModal 	= {{true}}
			@onNewRequesterSubmit		= {{this.onRequesterSubmit}}
			@parentModel				= {{this.ticket}}
			@module						= 'ticket'
			@onNewRequesterSubmit		= {{this.onRequesterSubmit}}
		/>`);

		await NewTicket.fillRequesterModalEmail('new_user_test@gmail.com');
		await NewTicket.fillRequesterModalFirstName('Test user name');
		await NewTicket.requesterModalCreateButton();

    assert.ok(errorFlash.calledWith(errorMessage), 'Error flash message is called with correct message');
	});
});
