import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, getContext, settled, typeIn } from '@ember/test-helpers';
import sinon from 'sinon';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set } from '@ember/object';
import { A } from '@ember/array';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import templatesList from 'freshservice/mirage/fixtures/ticket-templates';

import { MODULE_URLS } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import AutoCompleteField from 'freshservice/tests/pages/components/form-fields/autocomplete-control-model-page';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import multiWorkspaceFormFields from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';

const renderComponent = async (page) => {
	let context = getContext();
	context.set('page', page);
	await render(
		hbs`<UiComponents::CommonModule::NewForm @config={{this.config}} @page={{this.page}} @buttonsTargetId="form-footer"/>`
	);
	await settled();
};

const workspaceFieldMock = {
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
};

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

// TODO: This failed in the CI build only need to debug once timeout issue resolves
module('Integration | Component | ui-components/common-module/new-form - Workspace', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);
	});

	hooks.beforeEach(async function () {
		stubRouter();
		stubCurrentUser({
			userData:{
				privileged_workspaces:{
					manage_tickets: [8]
				}
			}
		});

		this.store = this.owner.lookup('service:store');
		set(this, 'ticketsService', this.owner.lookup('service:tickets'))
		this.server.loadFixtures('ticketFormFields');
		this.server.loadFixtures('workspaces');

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

		await this.store.findAll('workspace');
		await this.store.unloadAll('ticket-template');
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.store.unloadAll('workspace');
		this.owner.destroy('service:store');
		this.owner.destroy('service:marketplaceAdapter');
	});

	test('ESM Account - Workspace selection is shown and submit', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');
		// Just to ensure the store has no ticket data available
		await this.store.unloadAll('ticket');

		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				features: ['form_templates']
		}
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();
		assert.ok(NewTicket.hasWorkspaceSelection);
		await FormFields.selectSingle('workspaceId', '0');
		assert.equal(NewTicket.selectedWorkspace, 'HR Admin', 'Selected workspace name is shown in selection');
		await settled();
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await typeIn('[data-test-field-name="customFields.cust_1"] input', 'Custom value');

		await FormFields.selectSingle('workspaceId', '1');
		assert.equal(NewTicket.selectedWorkspace, 'Finance Admin', 'Selected workspace name is shown in selection');

		await FormFields.selectSingle('customFields.l1', '1');
		await FormFields.selectSingle('customFields.l2', '1');
		await FormFields.selectSingle('customFields.l3', '1');

		await NewTicket.save();
		assert.ok(successFlashSpy.calledOnce, 'Ticket is created');
		// TODO: To update the below assertion, will a spy to check the calledWith arguements
		let createdTicket = this.store.peekAll('ticket').findBy('isNew', false)
		assert.true(!!createdTicket.customFields['l1'], '1st level nested custom field exists');
		assert.true(!!createdTicket.customFields['l2'], '2nd level nested custom field exists');
		assert.true(!!createdTicket.customFields['l3'], '3nd level nested custom field exists');
		assert.false(!!createdTicket.customFields['cust_1'], 'HR workspace custom field is removed');
	})

  test('ESM Account - Selected template workspace is selected', async function(assert) {
		this.server.get('/api/_/ticket-templates', () => {
			templatesList.forEach((template) => {
				set(template, 'workspace_id', 8)
			});
			return {
				ticket_templates: templatesList,
				meta: { max_template_count: 0 }
			}
		});
		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				features: ['form_templates', 'business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();
    await FormFields.selectSingle('template', '0');
		await settled();
		assert.equal(NewTicket.selectedWorkspace, 'HR Admin');
  });

  test('ESM Account - Workspace specific business rule is applied', async function(assert) {

		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				temp_features: [],
				features: ['business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();
		await FormFields.selectSingle('workspaceId', '2');
		await settled();
		assert.ok(NewTicket.hasUrgency, 'This workspace does not have any business rule restriction');

		await FormFields.selectSingle('workspaceId', '0');
		await settled();
		assert.dom('[data-test-field-name="urgency"]').hasAttribute('hidden');
  });

	test('ESM Account - Workspace field is hidden in case of single option', async function(assert) {
		let formFields = A(this.server.db.ticketFormFields);
		let wsField = workspaceFieldMock;
		wsField.choices = [workspaceListData.workspaces[0]]
		formFields.push(wsField);
		this.store.unloadAll('workspace');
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
		assert.notOk(NewTicket.hasWorkspaceSelection);
	});

	test('ESM Account - Workspace field stays hidden when BR narrows workspace to single option on initial form load', async function(assert) {
		// Pre-populating form fields ensures the BR can execute during initBusinessRules,
		// setting brHasNarrowedWorkspaces=true before afterFormLoad's callback fires.
		this.store.pushPayload({ ticketFormFields: multiWorkspaceFormFields });
		const moduleFieldsService = this.owner.lookup('service:module-fields');
		moduleFieldsService.setFormFields(this.store.peekAll('ticket-form-field').toArray(), 'ticket');

		this.server.create('business-rule', {
			workspace_id: 1,
			condition_data: { all: null },
			action_data: {
				action: [{ name: ['workspace_id'], values: [8], property: 'populate' }]
			}
		});

		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			return {
				business_rules: schema.db.businessRules.where({ workspace_id: parseInt(request.params.id) }),
				user: {}
			};
		});

		stubCurrentAccount({ isMultiWorkspaceMode: true, features: ['business_rules'] });

		await renderComponent();

		assert.notOk(NewTicket.hasWorkspaceSelection, 'Workspace field stays hidden when BR narrows choices to a single workspace on form load');
	});

	test('ESM Account - Draft WS banner visbile check', async function(assert) {
		let currentUser = this.owner.lookup('service:current-user');
		let formFields = A(this.server.db.ticketFormFields);
		let wsField = workspaceFieldMock;
		let wsChoices = this.store.peekAll('workspace').toArray();
		wsChoices[0].state = 'draft';
		wsChoices[0].agentIds = [currentUser.userId];
		wsChoices[0].save();
		wsField.choices = wsChoices.map(workspace => ({
			id: parseInt(workspace.id),
			...workspace.toJSON()
		}));
		await this.store.pushPayload({ workspace: wsField.choices });
		formFields.push(wsField);
		this.server.get('/api/_/ws/1/ticket_form_fields', () => ({
			ticket_fields: formFields,
			meta: {
				visible_type_field: null,
				max_email_count: 50
			}
		}));
		stubCurrentUser({
			userData:{
				privileged_workspaces:{
					manage_tickets: [wsChoices[0].id]
				}
			}
		});
		const TEST_ACCOUNT = {
				isMultiWorkspaceMode: true,
				features: ['business_rules']
		}
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.ok(NewTicket.insetupBanner, 'Draft WS banner visbile');
		await NewTicket.bannerCloseIcon();
		assert.notOk(NewTicket.insetupBanner, 'Draft WS banner removed');
		await renderComponent();
		assert.notOk(NewTicket.insetupBanner, 'Draft WS banner is removed');
		window.localStorage.removeItem('storage:tickets/list/interface');
		resetStorages();
	});

	test('Only workspace specific fields are displayed', async function(assert) {
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['form_templates']
		}
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();
		assert.ok(NewTicket.wsCustomFieldHidden, 'This is not part of global workspace');
		assert.ok(NewTicket.nestedCustomFieldHidden, 'This is not part of global workspace');
		await FormFields.selectSingle('workspaceId', '1');
		await settled();
		assert.ok(NewTicket.nestedCustomFieldShown, 'Finance workspace specific is shown');
		await FormFields.selectSingle('workspaceId', '0');
		await settled();
		assert.ok(NewTicket.wsCustomFieldShown, 'HR Workspace specific custom field is shown');
		assert.ok(NewTicket.nestedCustomFieldHidden, 'This field is hidden when HR workspace is shown');
	});

	test('MSP_ENV: Workspace field is disabled', async function(assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		}
		this.set('config', {
			...this.config,
			uniqueId: 'related-tickets',
		});
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['form_templates']
		}
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();
		assert.ok(NewTicket.hasWorkspaceSelection);
		assert.equal(NewTicket.workspaceSelectionDisabled, 'true', 'Workspace field is disabled');
	});

	test('MSP_ENV: Switch Workspace to autocomplete control - Only workspace specific fields are displayed', async function(assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		}
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['form_templates'],
			msp: true
		}
		this.set('config', {
			...this.config,
			uniqueId: 'create-new-ticket'
		});
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.ok(AutoCompleteField.control.fieldVisible);
		await AutoCompleteField.control.clickRenderComponent();
		await AutoCompleteField.control.fillText('HR Admin');
		assert.ok(
			AutoCompleteField.control.dropdown.options.length > 0,
			'Dropdown has options'
		);
		await AutoCompleteField.control.selectFirstDropdownOption();
		assert.equal(AutoCompleteField.control.selectedItemText, 'HR Admin');
		await settled();
		assert.ok(NewTicket.wsCustomFieldShown, 'HR Workspace specific custom field is shown');
		assert.ok(NewTicket.nestedCustomFieldHidden, 'This field is hidden when HR workspace is shown');
	});

	test('MSP_ENV: autocomplete control hidden on single workspace mode', async function(assert) {
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: false,
			features: ['form_templates'],
			msp: true
		}
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		}

		this.set('config', {
			...this.config,
			uniqueId: 'create-new-ticket'
		});
		this.store.pushPayload({ workspaces: [{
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
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.notOk(AutoCompleteField.control.fieldVisible);
	});

	test('MSP_ENV: Switch Workspace to remove the selected requester', async function(assert) {
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['form_templates'],
			msp: true
		}
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		}
		const errorFlashSpy = spyFlashMessage('danger');
		this.set('config', {
			...this.config,
			uniqueId: 'create-new-ticket'
		});
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.ok(AutoCompleteField.control.fieldVisible);
		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterName);
		await AutoCompleteField.control.clickRenderComponent();
		await AutoCompleteField.control.fillText('HR Admin');
		assert.ok(
			AutoCompleteField.control.dropdown.options.length > 0,
			'Dropdown has options'
		);
		await AutoCompleteField.control.selectFirstDropdownOption();
		assert.equal(AutoCompleteField.control.selectedItemText, 'HR Admin');
		await NewTicket.fillSubject(MOCK_DATA.newTicket.subject);
		await NewTicket.fillDescription(MOCK_DATA.newTicket.description);
		await settled();
		await NewTicket.save();

		assert.ok(errorFlashSpy.calledOnce, 'Ticket is not created');
	});

	test('MSP_ENV: Add new requester has workspace field pre-selected WRT ticket workspace', async function(assert) {
		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true,
			features: ['form_templates'],
			msp: true
		}
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () { return 1; }
		}
		this.set('config', {
			...this.config,
			uniqueId: 'create-new-ticket'
		});
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent();
		assert.ok(AutoCompleteField.control.fieldVisible);
		await NewTicket.requesterInput();
		await NewTicket.fillRequesterInput(MOCK_DATA.newTicket.requesterName);
		await AutoCompleteField.control.clickRenderComponent();
		await AutoCompleteField.control.fillText('HR Admin');
		assert.ok(
			AutoCompleteField.control.dropdown.options.length > 0,
			'Dropdown has options'
		);
		await AutoCompleteField.control.selectFirstDropdownOption();
		assert.equal(AutoCompleteField.control.selectedItemText, 'HR Admin');

		await NewTicket.addNewRequesterLink();
		assert.ok(NewTicket.hasAddNewRequesterModal);

		assert.ok(NewTicket.hasAddNewRequesterWorkspaceSelection, 'Add new requester modal has workspace selection');
		assert.equal(NewTicket.addNewRequesterWorkspaceSelectionDisabled, 'true', 'Add new requester modal has workspace field disabled');
		assert.equal(NewTicket.addNewRequesterSelectedWorkspace, 'HR Admin', 'Add new requester modal has selected workspace name is shown as per the ticket wokspace');
	});
});
