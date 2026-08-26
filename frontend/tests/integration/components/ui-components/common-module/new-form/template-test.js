import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';
import allTypesOfFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import requesters from 'freshservice/mirage/fixtures/requesters';
import templatesList from 'freshservice/mirage/fixtures/ticket-templates';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { MODULE_URLS } from 'freshservice/utils/common';

import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { MODULE_CONFIG as CHANGE_MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import tickets from 'freshservice/mirage/fixtures/tickets';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import multiWorkspaceFormFields from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';
import AutoCompleteField from 'freshservice/tests/pages/components/form-fields/autocomplete-control-model-page';
import { A } from '@ember/array';
import { CHANGE_DEFAULT_SELECTED_OPTIONS, NEW_CHANGE_FIELDS_MAP } from 'freshservice/constants/changes/new-change';
import { NEW_CHANGE_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/change';

const MOCK_DATA = {
	newTicket: {
		requesterId: 'support@freshservice.com',
		email: 'abc@freshservice.com'
	}
};

const TEMPLATE_MODEL_NAME = `${MODULE_CONFIG.module}-template`;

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

const renderComponent = async () => {
	await render(hbs`
		{{!-- template-lint-disable block-indentation --}}
		<UiComponents::CommonModule::NewForm @config={{this.config}} @buttonsTargetId="form-footer"/>`
	);
};

module('Integration | Component | ui-components/common-module/new-form - Templates', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		const enabledFeatures = {
			temp_features: [],
			features: ['form_templates', 'cmdb']
		};
		stubCurrentAccount(enabledFeatures);
		stubRouter();

		this.set('config', {
			module: MODULE_CONFIG.module,
			excludedFields: TICKET_EXCLUDED_FIELDS,
			defaultSelectedOptions: {...TICKET_DEFAULT_SELECTED_OPTIONS, workspaceId: 2},
			listView: 'tickets.view',
			detailsView: MODULE_URLS.tickets,
			fieldsMap: NEW_TICKET_FIELDS_MAP,
			fieldConfig: NEW_TICKET_FILED_CONFIG,
			formTitle: 'fs.tickets.new_incident'
		});
	});

	hooks.beforeEach(async function() {
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: defaultFormFields
		}));

		this.store = this.owner.lookup('service:store');
	});

	hooks.afterEach(async function() {
		window.localStorage.removeItem('storage:entity-templates');
		resetStorages();

		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.owner.destroy('service:store');
	});

	test('Should be able to apply template with custom lookup field selection', async function (assert) {
		assert.expect(19+1);
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: allTypesOfFields
		}));

		await renderComponent();
		await FormFields.selectSingle('template', '0'); // Template has custom fields + section fields
		await settled();

		await FormFields.autocompleteSelectMultiple('customFields.lf_single_bo_set1', 'search', '0');
		await assertAllFieldValues(assert, 'selected with template value');

		const requesterField = await FormFields.getDataForField('requesterId', true);
		assert.equal(requesterField.selected, null, '[Requester] field is not updated as part of template');
	});

	test('Requester field should not be altered by applying template', async function (assert) {
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));

		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', requesters[0].details, '0');
		await FormFields.selectSingle('template', '0');
		await settled();

		const requesterField = await FormFields.getDataForField('requesterId', true);

		assert.equal(requesterField.selected, requesters[0].details, '[Requester] field is not updated as part of template');
	});

	test('Should be able to clear applied template', async function (assert) {
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates', 'cmdb', 'view_ci']
		});
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));
		await renderComponent();

		await FormFields.autocompleteSelectMultiple('requesterId', requesters[0].details, '0');
		await FormFields.selectSingle('template', '0');
		await settled();

		assert.equal(NewTicket.descriptionContent, 'Test description');
		const requesterField = await FormFields.getDataForField('requesterId', true);

		await NewTicket.clearAppliedTemplate();
		await settled();

		assert.equal(NewTicket.descriptionContent, '');
		assert.equal(requesterField.selected, requesters[0].details, '[Requester] field is not removed after clearing template');
	});

	test('Should be able to apply recent template', async function (assert) {
		const entityTemplates = this.owner.lookup('service:entity-templates');
		entityTemplates.addToRecentTemplates(TEMPLATE_MODEL_NAME, templatesList[0]);

		await renderComponent();

		await NewTicket.applyRecentTemplate();
		await settled();

		const templateField = await FormFields.getDataForField('template', true);

		assert.equal(templateField.selected, templatesList[0].name, '[Template] field is selected with first option value');
		assert.equal(NewTicket.descriptionContent, 'Test description');
		this.owner.destroy('service:entity-templates');
	});

	test('should update recent templates list when form submit is success', async function (assert) {
		const entityTemplatesService = this.owner.lookup('service:entity-templates');

		await renderComponent();

		await FormFields.selectSingle('template', '0');
		await settled();
		await FormFields.autocompleteSelectMultiple('requesterId', MOCK_DATA.newTicket.requesterId, '0');

		// Before submit make sure recent list is empty
		assert.notOk(NewTicket.hasRecentTemplates);

		await NewTicket.submitDropDown();
		await NewTicket.saveAndNew();

		entityTemplatesService.getRecentTemplates(TEMPLATE_MODEL_NAME);
		assert.equal(entityTemplatesService.getRecentTemplates(TEMPLATE_MODEL_NAME).length, 1);
		assert.ok(NewTicket.hasRecentTemplates);
		this.owner.destroy('service:entity-templates');
	});

	// 15.
	test('Should be able to retain add CC email after applying template', async function(assert) {
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: allTypesOfFields
		}));

		await renderComponent();

		assert.ok(document.querySelector('#add-cc-btn'), 'Should show Add CC button');

		await NewTicket.addCCBtn();

		await NewTicket.addCCInput();
		await NewTicket.fillAddCCInput(MOCK_DATA.newTicket.email);
		await NewTicket.addCCEmail();

		assert.equal(NewTicket.addCCText, MOCK_DATA.newTicket.email);

		await FormFields.selectSingle('template', '0'); // Template has custom fields + section fields
		await settled();
		assert.equal(NewTicket.addCCText, MOCK_DATA.newTicket.email);
	});

	test('Should be able to apply template with source as alert', async function (assert) {
		assert.expect(19);
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: allTypesOfFields
		}));

		this.server.get('/api/_/ticket-templates/:id', (schema, request) => {
			let ticketTemplates = Object.assign(
				templatesList.find((item) => item.id === request.params.id),
				{
					template_data: tickets.find(
						(t) => t.subject === 'Test ticket (With all custom fields set)'
					)
				}
			);
			ticketTemplates.template_data.source = 14;
			ticketTemplates.template_data.type = 'Alert';
			let ticketTemplatesClone = deepCloneNestedObject(ticketTemplates)

			return {
				ticket_template: ticketTemplatesClone
			};
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0'); // Template has custom fields + section fields
		await settled();

		await assertAllFieldValues(assert, 'selected with template value');
	});

	test('MSP_ENV: Should not effect the ability to apply template with source as alert because of workspace switch to autocomplete', async function (assert) {
		this.store.pushPayload({
			workspace: {
				id: 2,
				name: 'IT',
				agent_ids: []
			}
		})
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: multiWorkspaceFormFields
		}));
		this.server.get('/api/_/ticket-templates/:id', () => {
			return {
				"ticket_template": {
					"id": 16,
					"name": "Default template",
					"template_data": {
						"is_escalated": false,
						"workspace_id": 2,
						"type": null,
						"description": "<div style=\"font-size: 14px; font-family: -apple-system, BlinkMacSystemFont, &quot;Segoe UI&quot;, Roboto, &quot;Helvetica Neue&quot;, Arial, sans-serif;\"><p>template</p>\n</div>",
						"description_text": "",
						"custom_fields": {
							"major_incident_type": null,
							"business_impact": null,
							"impacted_locations": null,
							"no_of_customers_impacted": null
						}
					}
				}
			};
		});
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates'],
			msp: true
		});
		this.set('config', {
			...this.config,
			uniqueId: 'create-new-ticket'
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0'); // Template has custom fields + section fields
		await settled();
		assert.equal(AutoCompleteField.control.selectedItemText, 'IT');
	});

	test('MULTI_WORKSPACE: Tickets module - With only 1 accessible workspace (draft workspace not accessible) - After clearing template, business rules are re-fetched for the active workspace (FS-309213)', async function (assert) {
		const brWorkspaceIds = [];
		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			brWorkspaceIds.push(request.params.id);
			return { business_rules: A([]), user: {} };
		});
		const formFields = deepCloneNestedObject(multiWorkspaceFormFields);
		const wsFieldIndex = formFields.findIndex(f => f.name === 'workspace_id');
		if (wsFieldIndex !== -1) {
			formFields[wsFieldIndex] = {
				...formFields[wsFieldIndex],
				choices: [
					{ id: 1, name: 'Global', state: 'active', template_type: 'global', agent_ids: [], primary: false, restricted: false },
					{ id: 2, name: 'IT', state: 'active', template_type: 'it', agent_ids: [99999], primary: true, restricted: false },
					{ id: 3, name: 'HR', state: 'draft', template_type: 'hr', agent_ids: [], primary: false, restricted: false }
				]
			};
		}

		this.server.get('/api/_/ticket_form_fields', () => ({ ticket_fields: formFields }));
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => ({ ticket_fields: formFields, meta: {} }));
		this.server.get('/api/_/ticket-templates', () => ({
			ticket_templates: [
				{
					"name": "IT template",
					"id": 16,
					"type": "shared",
					"workspace_id": 2
				},
			],
			meta: {
				"max_template_count": 1
			}
		}));
		this.server.get('/api/_/ticket-templates/:id', () => ({
			ticket_template: {
				id: 16,
				name: 'IT template',
				template_data: {
					workspace_id: 2,
					description: '<p>x</p>',
					description_text: 'x',
					custom_fields: {}
				}
			}
		}));
		this.store.pushPayload({
			workspaces: [{ id: 2, name: 'IT', agent_ids: [99999], state: 'active', is_archived: false }]
		});
		// FS-309213: Bug is in account isMultiWorkspaceMode (ESM multi-workspace), not MSP product mode
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates', 'cmdb', 'business_rules'],
			msp: false,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ ...PLAY_GOD_USER, is_play_god: false, is_ws_play_god: false });
		this.set('config', {
			...this.config,
			defaultSelectedOptions: { ...TICKET_DEFAULT_SELECTED_OPTIONS, workspaceId: 2 },
			uniqueId: 'fs-309213-template-br'
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0');
		await settled();
		await NewTicket.clearAppliedTemplate();
		await settled();

		const lastBrWs = brWorkspaceIds[brWorkspaceIds.length - 1];
		assert.equal(
			lastBrWs,
			'2',
			'After template clear with single accessible workspace, business rules request uses the active workspace (not Global)'
		);
	});

	test('MULTI_WORKSPACE: Tickets module - With multiple active workspaces - After clearing template, business rules are to be re-fetched for the global workspace (FS-309213)', async function (assert) {
		const brWorkspaceIds = [];
		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			brWorkspaceIds.push(request.params.id);
			return { business_rules: A([]), user: {} };
		});
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: multiWorkspaceFormFields
		}));
		this.server.get('/api/_/ticket-templates', () => ({
			ticket_templates: [
					{
							"name": "IT template",
							"id": 16,
							"type": "shared",
							"workspace_id": 2
					},
			],
			meta: {
					"max_template_count": 1
			}
	}));
		this.server.get('/api/_/ticket-templates/:id', () => ({
			ticket_template: {
				id: 16,
				name: 'IT template',
				template_data: {
					workspace_id: 2,
					description: '<p>x</p>',
					description_text: 'x',
					custom_fields: {}
				}
			}
		}));
		this.store.pushPayload({
			workspace: { id: 2, name: 'IT', agent_ids: [] }
		});
		// FS-309213: Bug is in account isMultiWorkspaceMode (ESM multi-workspace), not MSP product mode
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates', 'cmdb', 'business_rules'],
			msp: false,
			isMultiWorkspaceMode: true
		});
		this.set('config', {
			...this.config,
			defaultSelectedOptions: { ...TICKET_DEFAULT_SELECTED_OPTIONS, workspaceId: 2 },
			uniqueId: 'fs-309213-template-br'
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0');
		await settled();
		await NewTicket.clearAppliedTemplate();
		await settled();

		const lastBrWs = brWorkspaceIds[brWorkspaceIds.length - 1];
		assert.equal(
			lastBrWs,
			'1',
			'After template clear, business rules request uses the global workspace'
		);
	});

	test('SINGLE_WORKSPACE: Tickets module - After clearing template, business rules are re-fetched for the primary workspace (FS-309213)', async function (assert) {
		const brWorkspaceIds = [];
		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			brWorkspaceIds.push(request.params.id);
			return { business_rules: A([]), user: {} };
		});

		let singleWorkspaceFields = deepCloneNestedObject(multiWorkspaceFormFields);
		singleWorkspaceFields = singleWorkspaceFields.filter(f => f.name !== 'workspace_id');
		this.server.get('/api/_/ticket_form_fields', () => ({
			ticket_fields: singleWorkspaceFields
		}));
		this.server.get('/api/_/ticket-templates', () => ({
			ticket_templates: [
				{
					"name": "IT template",
					"id": 16,
					"type": "shared",
					"workspace_id": 2
				},
			],
			meta: {
				"max_template_count": 1
			}
		}));
		this.server.get('/api/_/ticket-templates/:id', () => ({
			ticket_template: {
				id: 16,
				name: 'IT template',
				template_data: {
					workspace_id: 2,
					description: '<p>x</p>',
					description_text: 'x',
					custom_fields: {}
				}
			}
		}));
		this.store.pushPayload({
			workspace: { id: 2, name: 'Primary', agent_ids: [] }
		});
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates', 'cmdb', 'business_rules'],
			msp: false,
			isSingleWsMode: true
		});
		this.set('config', {
			...this.config,
			defaultSelectedOptions: { ...TICKET_DEFAULT_SELECTED_OPTIONS, workspaceId: 2 },
			uniqueId: 'fs-309213-template-br'
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0');
		await settled();
		await NewTicket.clearAppliedTemplate();
		await settled();

		const lastBrWs = brWorkspaceIds[brWorkspaceIds.length - 1];
		assert.equal(
			lastBrWs,
			'2',
			'After template clear in single workspace mode, business rules request uses the primary workspace (ID 2)'
		);
	});

	test('MULTI_WORKSPACE: Other Modules - After clearing template, business rules are re-fetched for the global workspace (FS-309213)', async function (assert) {
		const brWorkspaceIds = [];
		this.server.get('/api/_/ws/:id/business_rules', (schema, request) => {
			brWorkspaceIds.push(request.params.id);
			return { business_rules: A([]), user: {} };
		});
		let formFields = deepCloneNestedObject(multiWorkspaceFormFields);
		const wsFieldIndex = formFields.findIndex(f => f.name === 'workspace_id');
		if (wsFieldIndex !== -1) {
			formFields[wsFieldIndex] = {
				...formFields[wsFieldIndex],
				choices: [
					{ id: 1, name: 'Global', state: 'active', template_type: 'global', agent_ids: [], primary: false, restricted: false },
					{ id: 2, name: 'IT', state: 'active', template_type: 'it', agent_ids: [99999], primary: true, restricted: false },
					{ id: 3, name: 'HR', state: 'draft', template_type: 'hr', agent_ids: [], primary: false, restricted: false }
				]
			};
		}
		// Change module renders maintenance window field; required by executeChangeMatchingWindow
		formFields.push({
			id: 21000408999,
			name: 'change_window',
			label: 'Maintenance Window',
			field_type: 'default_change_window',
			required: false,
			required_for_closure: false,
			workspace_id: 1,
			default_field: true,
			choices: []
		});

		formFields = formFields.map((field) => ({ ...field, fieldType: field.field_type }));

		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return { agents: [], groups: [] };
		});
		this.server.post('/api/_/change_windows/matching_windows', () => ({ change_windows: [] }));
		this.server.get('/api/_/ws/:id/change-management/matching-lifecycle-info', () => ({ state_flow: {} }));
		const getChangeFormFields = () => {
			return { change_fields: formFields };
		}
		this.server.get('/api/_/change_form_fields', getChangeFormFields);
		this.server.get('/api/_/ws/:id/change_form_fields', getChangeFormFields);
		this.server.get('/api/_/change-templates', () => ({
			change_templates: [
				{
					"name": "IT template",
					"id": 16,
					"type": "shared",
					"workspace_id": 2
				},
			],
			meta: {
				"max_template_count": 1
			}
		}));
		this.server.get('/api/_/change-templates/:id', () => ({
			change_template: {
				id: 16,
				name: 'IT template',
				template_data: {
					workspace_id: 2,
					description: '<p>x</p>',
					description_text: 'x',
					custom_fields: {}
				}
			}
		}));
		this.store.pushPayload({
			workspaces: [{ id: 2, name: 'IT', agent_ids: [99999], state: 'active', is_archived: false }]
		});
		stubCurrentAccount({
			temp_features: [],
			features: ['form_templates', 'cmdb', 'business_rules', 'itil_modules'],
			msp: false,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({ ...PLAY_GOD_USER, is_play_god: false, is_ws_play_god: false });
		this.set('config', {
			...this.config,
			module: CHANGE_MODULE_CONFIG.module,
			defaultSelectedOptions: CHANGE_DEFAULT_SELECTED_OPTIONS,
			fieldsMap: NEW_CHANGE_FIELDS_MAP,
			fieldConfig: NEW_CHANGE_FIELD_CONFIG,
			uniqueId: 'fs-309213-template-br'
		});

		await renderComponent();
		await FormFields.selectSingle('template', '0');
		await settled();
		await NewTicket.clearAppliedTemplate();
		await settled();

		const lastBrWs = brWorkspaceIds[brWorkspaceIds.length - 1];
		assert.equal(
			lastBrWs,
			'1',
			'After template clear with single accessible workspace, business rules request uses the global workspace'
		);
	});

  test('MSP_ENV: Selecting a global workspace template clears workspace selection (forces user choice)', async function (assert) {
    // Ensure WS field renders in MSP flow
    this.server.get('/api/_/ticket_form_fields', () => ({
      ticket_fields: multiWorkspaceFormFields
    }));

    // Template carries GLOBAL workspace id (1)
    this.server.get('/api/_/ticket-templates/:id', () => {
      return {
        ticket_template: {
          id: 16,
          name: 'Global template',
          template_data: {
            workspace_id: 1
          }
        }
      };
    });

    // MSP enabled so workspace field is autocomplete
    stubCurrentAccount({
      temp_features: [],
      features: ['form_templates'],
      msp: true
    });
    this.set('config', {
      ...this.config,
      uniqueId: 'create-new-ticket'
    });

    await renderComponent();
    await FormFields.selectSingle('template', '0');
    await settled();

    // Expect workspace selection to be cleared
    assert.true(AutoCompleteField.control.emptyPlaceholder, 'Workspace selection is cleared for global template');
  });

	test('MSP_ENV: Retain the custom field values from global template when changing the workspace', async function (assert) {
			const customFieldsGlobal = [{
				"id": 21000408645,
				"label": "custom field global",
				"description": "",
				"field_type": "custom_text",
				"created_at": "2023-02-01T12:16:14-05:00",
				"updated_at": "2023-02-01T12:16:14-05:00",
				"position": 13,
				"required_for_closure": false,
				"name": "cust_1",
				"default_field": false,
				"required_for_agents": false,
				"customers_can_edit": true,
				"label_for_customers": "Cust 1",
				"required_for_customers": false,
				"displayed_to_customers": true,
				"belongs_to_section": false,
				"choices": [],
				"nested_fields": [],
				"sections": [],
				"workspace_id": 1,
				"export_label": "Cust 1",
				"content": null,
				"displayed_to_agents": true,
				"lookup_config": null,
				"deleted": false
			}];
			const customFieldsHRWorkspace = [{
				"id": 21000409645,
				"label": "custom field client",
				"description": "",
				"field_type": "custom_text",
				"created_at": "2023-02-01T12:16:14-05:00",
				"updated_at": "2023-02-01T12:16:14-05:00",
				"position": 13,
				"required_for_closure": false,
				"name": "cust_cli_1",
				"default_field": false,
				"required_for_agents": false,
				"customers_can_edit": true,
				"label_for_customers": "Cust 1",
				"required_for_customers": false,
				"displayed_to_customers": true,
				"belongs_to_section": false,
				"choices": [],
				"nested_fields": [],
				"sections": [],
				"workspace_id": 8,
				"export_label": "custom field client",
				"content": null,
				"displayed_to_agents": true,
				"lookup_config": null,
				"deleted": false
			}];
			const customFieldsFinanceWorkspace = [{
				"id": 21000409695,
				"label": "custom field client",
				"description": "",
				"field_type": "custom_text",
				"created_at": "2023-02-01T12:16:14-05:00",
				"updated_at": "2023-02-01T12:16:14-05:00",
				"position": 13,
				"required_for_closure": false,
				"name": "cust_cli_2",
				"default_field": false,
				"required_for_agents": false,
				"customers_can_edit": true,
				"label_for_customers": "Cust 1",
				"required_for_customers": false,
				"displayed_to_customers": true,
				"belongs_to_section": false,
				"choices": [],
				"nested_fields": [],
				"sections": [],
				"workspace_id": 8,
				"export_label": "custom field client",
				"content": null,
				"displayed_to_agents": true,
				"lookup_config": null,
				"deleted": false
			}];
			this.store.pushPayload({
				workspace: {
					id: 1,
					name: 'Global Workspace'
				}
			})
			this.server.get('/api/_/ticket-templates', () => ({
				"ticket_templates": [
					{
						"name": "Access Revocation Request",
						"id": 17,
						"type": "shared",
						"workspace_id": 1
					},
					{
						"name": "Hardware Replacement Request",
						"id": 19,
						"type": "shared",
						"workspace_id": 4
					}
				]
			}));
			this.server.get('/api/_/ws/8/ticket_form_fields', () => {
				return {
					ticket_fields: [...multiWorkspaceFormFields, ...customFieldsGlobal, ...customFieldsHRWorkspace]
				};
			});
			this.server.get('/api/_/ws/11/ticket_form_fields', () => {
				return {
					ticket_fields: [...multiWorkspaceFormFields, ...customFieldsGlobal, ...customFieldsFinanceWorkspace]
				};
			});
			this.server.get('/api/_/ticket_form_fields', () => {
				return {
					ticket_fields: [...multiWorkspaceFormFields, ...customFieldsGlobal]
				};
			});

			// Template carries GLOBAL workspace id (1)
			this.server.get('/api/_/ticket-templates/:id', () => {
				return {
					ticket_template: {
						id: 17,
						name: 'Access Revocation Request',
						template_data: {
							workspace_id: 1,
							urgency: 1,
							custom_fields: {
								cust_1: 'test'
							}
						}
					}
				};
			});

			// MSP enabled so workspace field is autocomplete
			stubCurrentAccount({
				temp_features: [],
				features: ['form_templates'],
				msp: true
			});
			this.set('config', {
				...this.config,
				uniqueId: 'create-new-ticket'
			});

			await renderComponent();
			await FormFields.selectSingle('template', '0');
			await settled();

			await AutoCompleteField.control.clickRenderComponent();
			await AutoCompleteField.control.fillText('HR Admin');
			await AutoCompleteField.control.selectFirstDropdownOption();
			await settled();

			let urgencyField = await FormFields.getDataForField('urgency', true);
			assert.equal(urgencyField.selected, 'Low', '[Urgency] field is selected with default value - Low');

			let customFieldValue = await FormFields.getTextBoxValue('customFields.cust_1');
			assert.equal(customFieldValue, 'test', '[Custom field] field is selected with template value - test');

			await AutoCompleteField.control.clickRenderComponent();
			await AutoCompleteField.control.fillText('Finance Admin');
			await AutoCompleteField.control.selectFirstDropdownOption();
			await settled();

			let financeCustomFieldValue = await FormFields.getTextBoxValue('customFields.cust_cli_2');
			assert.equal(financeCustomFieldValue, undefined, 'No value set');
	});
});
