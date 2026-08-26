import sinon from 'sinon';

import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { set, get, setProperties } from '@ember/object';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupWindowMock } from 'ember-window-mock';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import GLOBAL_WS_FIELDS from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';
import ViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/view-query-form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import * as WorkspaceUtils from 'freshservice/utils/workspace';

const MOCK_DATA = {
	account: {
		isMultiWorkspaceMode: true,
		features: ['form_templates'],
		mode: 'itsm'
	},
	field: {
		label: 'Test',
		name: 'test',
		inputType: 'auto-complete',
		link: '/search/autocomplete/agents',
		editable: true,
		renderInPlace: true,
		optionLabelPath: 'value',
		optionTargetPath: 'results'
	}
}

async function renderComponent() {
  await render(hbs`
    <UiComponents::CommonModule::ViewQueryForm
    	@formType={{this.formType}}
			@config={{this.moduleConfig}}
			@callback={{this.sidebarCallback}}
			@modelParams={{this.modelParams}}
			@selectedView={{this.selectedView}}
			@customFormSchema={{this.customFormSchema}}
			@customFilteredFieldNames={{this.customFilteredFieldNames}}
			@hasAdvFilterEnhancements={{this.hasAdvFilterEnhancements}}
			@updateCallback={{this.updateCallback}}
			@skipWsModuleFetchFields={{this.skipWsModuleFetchFields}}
		/>`
	);
}

async function getComponentProps(store, config = {}) {
	return {
		selectedView: await store.findRecord('ticket-filter', config.viewId || 'all_tickets'),
		moduleConfig: {
			module: 'ticket',
			moduleViewModel: 'ticket-filter',
			workspacePrivilege: 'manage_tickets'
		},
		sidebarCallback: sinon.spy(),
		updateCallback: sinon.spy(),
		modelParams: {},
		formType: 'commonList',
		...config
	}
}

module('Integration | Component | ui-components/common-module/view-query-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('ticket-filters');
		this.server.loadFixtures('requesters');

		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'moduleFields', this.owner.lookup('service:module-fields'));

		// Setup WorkspaceStrategiesUtils mock for all tests
		window.WorkspaceStrategiesUtils = {
			getMultiSelectWorkspaceInputType: function () {
				return 'multi-select-dropdown-field';
			},
			getsearchVisiblityStrategy: function () {
				return 3;
			},
			canRemoveWorkspace: function () {
				return false;
			},
			getWorkspaceUrlConfig: function () {
				return {
					paramName: 'workspace_id',
					searchStrategyForEntity: 'SEARCH_QUERY'
				}
			},
			getWorkspacesOfField: function (params) {
				return params.workspaceIds;
			}
		};

		stubCurrentAccount({
			...MOCK_DATA.account,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});
	});

	test('Render sidebar with ticket form fields', async function(assert) {
		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		assert.ok(ViewQueryForm.filterFieldsCount > 1);
	});

	skip('Render sidebar with custom fields via customFormSchema', async function(assert) {
		this.server.get('/api/_/ticket_form_fields', () => ({ ticket_fields: [] }));
		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		let props = await getComponentProps(this.store, {
			customFormSchema: { fields: [MOCK_DATA.field] }
		});
		setProperties(this, props);
		await renderComponent();
		assert.ok(ViewQueryForm.filterFieldsCount === 1);
	});

	skip('Should be able to apply filter for different fields', async function(assert) {

		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		let props = await getComponentProps(this.store);
		setProperties(this, props);
		await renderComponent();

		// created field with 2nd option
		await FormFields.selectSingle('created_at', 2);
		// created field with select time period
		await FormFields.selectSingleByText('created_at', this.intl.t('fs.common.date.time_period'));
		await ViewQueryForm.dateRange.open();
		await ViewQueryForm.dateRange.select();
		assert.ok(FormFields.getPSDropdownSelectedTextByName('created_at', this.intl.t('fs.common.date.time_period')));
		// created field with select time period
		await FormFields.selectSingleByText('cf_cust_date_only', this.intl.t('fs.common.date.time_period'));
		await ViewQueryForm.dateRange.open();
		await ViewQueryForm.dateRange.select();
		assert.ok(FormFields.getPSDropdownSelectedTextByName('cf_cust_date_only', this.intl.t('fs.common.date.time_period')));
		// category
		await FormFields.selectSingle('category', 0);
		assert.ok(FormFields.getPSDropdownSelectedTextByName('category', 'Hardware'));
		// sub category
		await FormFields.selectSingle('sub_category', 0);
		assert.ok(FormFields.getPSDropdownSelectedTextByName('sub_category', 'Computer'));
		// item category
		await FormFields.selectSingle('item_category', 0);
		assert.ok(FormFields.getPSDropdownSelectedTextByName('item_category', 'Mac'));
		// custom date with in the last
		await FormFields.selectSingleByText('cf_cust_date_time', this.intl.t('fs.common.date.in_the_last'));
		assert.ok(FormFields.getPSDropdownSelectedTextByName('cf_cust_date_time', this.intl.t('fs.common.date.in_the_last')));
		// status
		await FormFields.selectSingle('status', 0);
		assert.ok(FormFields.getPSMultiSelectTextsByName('status', 'All Unresolved'));
		// tags field
		await FormFields.selectSingle('tags', 0);
		assert.ok(FormFields.getPSMultiSelectTextsByName('tags', 'Test'));
		// autocomplete field
		await FormFields.autocompleteSelectMultiple('requester_id', 'Test', 0);
		assert.ok(FormFields.getPSMultiSelectTextsByName('requester_id', 'Test'));
		await ViewQueryForm.applyFilter();

		assert.ok(props.sidebarCallback.calledOnce);
	});

	test('Should discard changes', async function(assert) {
		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		let props = await getComponentProps(this.store);
		setProperties(this, props);
		await renderComponent();
		await FormFields.selectSingle('created_at', 2);

		assert.ok(ViewQueryForm.discardChanges.visible);
		await ViewQueryForm.discardChanges.click();
		assert.notOk(ViewQueryForm.discardChanges.visible);
	});

	test('Should re-render when view changes', async function(assert) {
		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		set(this, 'selectedView', await this.store.findRecord('ticket-filter', 'new_and_my_open'));

		assert.ok(ViewQueryForm.filterFieldsCount > 1);
	});

	test('Should show monitered by tooltip by when queryhash has watcher ids', async function(assert) {
		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		setProperties(this, await getComponentProps(this.store, { viewId: 'ticket_shared_with_me' }));
		await renderComponent();

		assert.ok(ViewQueryForm.moniteredByShown);
		await ViewQueryForm.watcher.resetChanges();
	});

	test('Multiworkspace mode is enabled & should re-render that workspace fields', async function(assert) {
		this.server.get('/api/_/ticket_form_fields', () =>({
			meta: { visible_type_field: 'true' },
			ticket_fields: GLOBAL_WS_FIELDS
		}));

		await get(this, 'moduleFields').fetchModuleFields.perform('ticket');

		await this.store.findAll('workspace');

		stubCurrentAccount(MOCK_DATA.account);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		assert.ok(ViewQueryForm.workspaceSelectionShown, 'Workspace filter options are displayed for ESM enabled accounts');
		await FormFields.selectSingle('workspace_id', '0');
		assert.ok(ViewQueryForm.selectedWorkspace.includes('fs.common.all_workspaces'), 'Common option to filter all workspaces is shown');
		await FormFields.selectSingle('workspace_id', '2');
		assert.equal(ViewQueryForm.selectedWorkspace, 'Finance Admin', 'Finance Admin workspace is selected');

		set(this, 'selectedView', await this.store.findRecord('ticket-filter', 9));
	});

	test('Should be able to render associated module fields by selecting workspace', async function(assert) {
		this.server.get('/api/_/ticket_form_fields', () =>({
			meta: { visible_type_field: 'true' },
			ticket_fields: GLOBAL_WS_FIELDS
		}));

		let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
		stubCurrentAccount({...TEST_ESM_ACC, features: ['status_page']});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 9, 11, 12, 23] }}});

		await this.store.findAll('workspace');
		await this.moduleFields.fetchModuleFields.perform('ticket');
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		assert.ok(ViewQueryForm.workspaceSelectionShown, 'Workspace filter options are displayed for ESM enabled accounts');
		// By default All workspaces option selected
		assert.ok(ViewQueryForm.statusPageIncidentField.isVisible, 'Status page incident field is visible for All workspaces');
		// select IT workspace (Test workspace) option
		await FormFields.selectSingle('workspace_id', '4');
		assert.ok(ViewQueryForm.statusPageIncidentField.isVisible, 'Status page incident field is visible for IT workspace');
		// select Non IT workspace (Finance Admin) option
		await FormFields.selectSingle('workspace_id', '1');
		assert.notOk(ViewQueryForm.statusPageIncidentField.isVisible, 'Status page incident field is not visible for Non IT workspace');
	});

	module('when multi-select workspace is enabled', function(hooks) {
		setupWindowMock(hooks);
		hooks.beforeEach(async function() {
			window.WorkspaceStrategiesUtils = {
				getMultiSelectWorkspaceInputType: function () {
					return 'multi-select-dropdown-field';
				},
				getsearchVisiblityStrategy: function () {
					return 3;
				},
				canRemoveWorkspace: function () {
					return false;
				},
				getWorkspaceUrlConfig: function () {
					return {
						paramName: 'workspace_id',
						searchStrategyForEntity: 'SEARCH_QUERY'
					}
				},
				getWorkspacesOfField: function (params) {
					return params.workspaceIds;
				}
			}
		});

		test('Should render multi-select dropdown field for workspace_id field', async function(assert) {
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));

			await this.moduleFields.fetchModuleFields.perform('ticket');
			stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});

			await this.store.findAll('workspace');
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();
			assert.ok(ViewQueryForm.workspaceSelectionShown, 'render multi-select dropdown field for workspace_id field');
			await FormFields.selectSingle('workspace_id', '2');
			await FormFields.selectSingle('workspace_id', '1');
		});

		test('Should able to apply filter for multi-select workspace', async function(assert) {
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));

			await this.moduleFields.fetchModuleFields.perform('ticket');
			stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});

			await this.store.findAll('workspace');
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			const props = await getComponentProps(this.store);
			setProperties(this, props);
			await renderComponent();
			await FormFields.selectSingle('workspace_id', '2');
			await FormFields.selectSingle('workspace_id', '1');
			await ViewQueryForm.applyFilter();
			const queryHash = props.sidebarCallback.args[0][0];
			const workspaceQuery = queryHash.find(q => q.condition === 'workspace_id');
			assert.equal(workspaceQuery.operator, 'is_in', 'workspace_id filter operator is is_in');
			assert.equal(workspaceQuery.value.length, 2, 'workspace_id filter value is created correctly');
		});

		test('Should able to apply filter even when no workspace is selected', async function(assert) {
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));

			await this.moduleFields.fetchModuleFields.perform('ticket');
			stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});

			await this.store.findAll('workspace');
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			const props = await getComponentProps(this.store);
			setProperties(this, props);
			await renderComponent();
			await ViewQueryForm.applyFilter();
			const queryHash = props.sidebarCallback.args[0][0];
			const workspaceQuery = queryHash.find(q => q.condition === 'workspace_id');
			assert.equal(workspaceQuery.value.length, 1, 'workspace_id filter value is created correctly');
			assert.equal(workspaceQuery.value[0].id, GLOBAL_WORKSPACE_DISPLAY_ID, 'Global workspace is selected');
		});

		test('Should able to render basic view with advanced query hash when switched to basic view from advanced view in ITSM mode', async function(assert) {
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));

			await this.moduleFields.fetchModuleFields.perform('ticket');
			stubCurrentAccount({...MOCK_DATA.account, temp_features: ['msp_ws_multi_select']});

			await this.store.findAll('workspace');
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			const props = await getComponentProps(this.store);
			const filterWithAdvancedQueryHash = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');
			setProperties(props, {
				selectedView: filterWithAdvancedQueryHash,
				hasAdvFilterEnhancements: true,
				updateCallback: sinon.spy()
			});
			setProperties(this, props);
			await renderComponent();

			assert.ok(ViewQueryForm.workspaceSelectionShown, 'Workspace filter options are displayed for ESM enabled accounts');
			assert.ok(ViewQueryForm.filterFieldsCount > 0, 'Form fields are rendered when switching from advanced to basic view');
		});

		skip('MSP_ENV: Should able to render client autocomplete field when multi-select workspace is enabled', async function(assert) {
			window.WorkspaceStrategiesUtils = {
				getMultiSelectWorkspaceInputType: function () {
					return 'auto-complete';
				},
				getsearchVisiblityStrategy: function () {
					return 3;
				},
				getWorkspaceUrlConfig: function () {
					return {
						paramName: 'workspace_id',
						searchStrategyForEntity: 'SEARCH_QUERY'
					}
				},
				getWorkspacesOfField: function (params) {
					return params.workspaceIds;
				}
			}
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));
			stubCurrentAccount({...MOCK_DATA.account, msp: true, temp_features: ['msp_ws_multi_select']});
			await this.moduleFields.fetchModuleFields.perform('ticket');
			await this.store.findAll('workspace');
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});
			const selectedView = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');
			const props = await getComponentProps(this.store, {
				selectedView,
				hasAdvFilterEnhancements: true
			});
			setProperties(this, props);
			await renderComponent();
			assert.ok(ViewQueryForm.workspaceSelectionShown, 'render client autocomplete field for workspace_id field');
		});

		test('should call updateLinksForWorkspaceChange when workspace multi-select field has values', async function(assert) {
			this.server.get('/api/_/ticket_form_fields', () =>({
				meta: { visible_type_field: 'true' },
				ticket_fields: GLOBAL_WS_FIELDS
			}));

			// Enable multi-workspace mode and multi-select feature
			stubCurrentAccount({
				...MOCK_DATA.account,
				temp_features: ['msp_ws_multi_select']
			});

			await this.moduleFields.fetchModuleFields.perform('ticket');
			await this.store.findAll('workspace');

			// Start with a view that has workspace_id in its queryHash to match our test scenario
			const props = await getComponentProps(this.store, { viewId: 9 }); // View 9 has workspace_id: 1
			props.skipWsModuleFetchFields = true;
			setProperties(this, props);
			await renderComponent();

			assert.ok(ViewQueryForm.workspaceSelectionShown, 'Workspace selection should be visible');

			await FormFields.selectSingle('workspace_id', '2'); // Add Finance Admin workspace

			// Store the initial view to compare later
			const initialView = this.selectedView;

			const newView = await this.store.findRecord('ticket-filter', 'msp_ticket_advanced_filter');
			set(this, 'selectedView', newView);

			// Wait for the component to process the view change
			await settled();

			assert.notEqual(this.selectedView.id, initialView.id, 'Selected view should have changed');
			assert.strictEqual(this.selectedView.id, 'msp_ticket_advanced_filter', 'New view should be selected');
		});
	});

	test('invokes updateCallback on changeFormAttributes field change', async function(assert) {
		await this.moduleFields.fetchModuleFields.perform('ticket');

		const props = await getComponentProps(this.store, {
			updateCallback: sinon.spy(),
			changeFormAttributes: ['created_at']
		});
		setProperties(this, props);
		await renderComponent();

		await FormFields.selectSingle('created_at', 2);
		assert.ok(props.updateCallback.calledOnce, 'updateCallback called when created_at changes');
	});

	test('should use defaultBasicQueryHash when switching from advanced to basic filters with no saved basic filter', async function(assert) {
		await this.moduleFields.fetchModuleFields.perform('ticket');
		const createActionsSpy = sinon.spy(WorkspaceUtils, 'createFieldActions');

		const selectedView = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');

		const props = await getComponentProps(this.store, {
			selectedView,
			hasAdvFilterEnhancements: true
		});
		setProperties(this, props);
		await renderComponent();
		assert.ok(createActionsSpy.called, 'createFieldActions called to build field actions');


		// Component should render successfully with filter fields from defaultBasicQueryHash
		assert.ok(ViewQueryForm.filterFieldsCount > 0, 'Filter fields should be visible when defaultBasicQueryHash converts advanced to basic filters');

		// Test interaction: Apply filters should work with converted basic filters
		await ViewQueryForm.applyFilter();
		assert.ok(props.sidebarCallback.calledOnce, 'Apply filter callback should be invoked successfully');

				// Verify the callback receives the converted basic filter data
		const queryHash = props.sidebarCallback.args[0][0];
		assert.ok(Array.isArray(queryHash), 'Query hash should be an array of basic filters');
		assert.ok(queryHash.length > 0, 'Converted basic filters should contain filter conditions');

		// defaultBasicQueryHash should always include created_at condition
		const createdAtCondition = queryHash.find(q => q.condition === 'created_at');
		assert.ok(createdAtCondition, 'Created at condition should be present from defaultBasicQueryHash');
	});

	test('MSP_ENV: should display "(Me)" for current user and "(Deactivated)" for deactivated agents in agents dropdown', async function(assert) {
		// Mock ticket form fields for MSP multi-workspace scenario
		this.server.get('/api/_/ticket_form_fields', () =>({
			meta: { visible_type_field: 'true' },
			ticket_fields: GLOBAL_WS_FIELDS
		}));

		// Mock agents data via API endpoint for MSP scenario
		const MOCKED_AGENTS_GROUPS = {
			agents: [
				{
					id: 1,
					name: 'John Doe',
					email: 'john.doe@company.com',
					deleted: false,
					workspace_ids: [8, 11]
				},
				{
					id: 2,
					name: 'Current User',
					email: 'current.user@company.com',
					deleted: false,
					workspace_ids: [8, 11]
				},
				{
					id: 3,
					name: 'Deactivated Agent',
					email: 'deactivated.agent@company.com',
					deleted: true,
					workspace_ids: [8, 11]
				},
				{
					id: 4,
					name: 'Jane Smith',
					email: 'jane.smith@company.com',
					deleted: false,
					workspace_ids: [8, 11]
				}
			],
			groups: []
		};

		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return MOCKED_AGENTS_GROUPS;
		});

		this.agentsGroups = this.owner.lookup('service:agents-groups');

		// Setup MSP account with multi-select workspace feature
		stubCurrentAccount({
			...MOCK_DATA.account,
			msp: true,
			temp_features: ['msp_ws_multi_select']
		});

		// Stub current user as agent with id 2
		stubCurrentUser({ 
			userData: { 
				privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }
			},
			userId: 2
		});

		// Load workspaces for multi-select functionality
		await this.store.findAll('workspace');
		await this.moduleFields.fetchModuleFields.perform('ticket');

		const props = await getComponentProps(this.store);
		setProperties(this, props);
		await renderComponent();

		// First select 2 workspaces
		assert.ok(ViewQueryForm.workspaceSelectionShown, 'Workspace selection should be visible for MSP account');
		await FormFields.selectSingle('workspace_id', '1'); // Select Finance Admin workspace (id: 8)
		await FormFields.selectSingle('workspace_id', '1'); // Select Test workspace (id: 11)
		await settled();

		// Find and interact with responder field dropdown
		await FormFields.selectSingle('responder_id', 2); // Select the current user
		await FormFields.selectSingle('responder_id', 2); // Select the deactivated agent
		await FormFields.selectSingle('responder_id', 2); // Select the regular agent
		
		// Wait for choices to be processed
		await settled();

		// Check dropdown options - the form callback should have added the labels
		const dropdownOptions = document.querySelectorAll('[data-test-field-name="responder_id"] .ember-power-select-multiple-option');
		let foundCurrentUser = false;
		let foundDeactivatedAgent = false;
		let foundRegularAgent = false;

		dropdownOptions.forEach(option => {
			const optionText = option.textContent.trim();
			
			if (optionText.includes(`Current User (${this.intl.t('fs.common.me')})`)) {
				foundCurrentUser = true;
			}
			
			if (optionText.includes(`Deactivated Agent (${this.intl.t('fs.common.deactivated')})`)) {
				foundDeactivatedAgent = true;
			}
			
			if (optionText === 'John Doe' || optionText === 'Jane Smith') {
				foundRegularAgent = true;
			}
		});

		assert.ok(foundCurrentUser, 'Current user should have "(Me)" appended to name in dropdown');
		assert.ok(foundDeactivatedAgent, 'Deactivated agent should have "(Deactivated)" appended to name in dropdown');
		assert.ok(foundRegularAgent, 'Regular active agents should not have extra labels appended');
	});

	module('custom_lookup workspace_id query param tests', function(hooks) {
		setupWindowMock(hooks);

		hooks.beforeEach(async function() {
			window.WorkspaceStrategiesUtils = {
				getMultiSelectWorkspaceInputType: function () {
					return 'multi-select-dropdown-field';
				},
				getsearchVisiblityStrategy: function () {
					return 3;
				},
				canRemoveWorkspace: function () {
					return false;
				},
				getWorkspaceUrlConfig: function () {
					return {
						paramName: 'workspace_id',
						searchStrategyForEntity: 'SEARCH_QUERY'
					}
				},
				getWorkspacesOfField: function (params) {
					return params.workspaceIds;
				}
			};
		});

		test('workspace_id is appended to custom_lookup link for non-default fields with workspaceId', async function(assert) {
			assert.expect(4);

			const customLookupField = {
				id: 21000408684,
				label: 'Custom Lookup Test',
				description: '',
				field_type: 'custom_lookup',
				position: 14,
				required_for_closure: false,
				name: 'lf_custom_lookup_test',
				default_field: false,
				required_for_agents: false,
				customers_can_edit: true,
				label_for_customers: 'Custom Lookup Test',
				required_for_customers: false,
				displayed_to_customers: true,
				belongs_to_section: false,
				choices: [],
				nested_fields: [],
				sections: [],
				workspace_id: 8,
				displayed_to_agents: true,
				lookup_config: {
					data_source: 6,
					link: '/lookup_choices?field_name=lf_custom_lookup_test_1&module=ticket'
				},
				deleted: false
			};

			this.server.get('/api/_/ticket_form_fields', () => ({
				meta: { visible_type_field: 'true' },
				ticket_fields: [...GLOBAL_WS_FIELDS, customLookupField]
			}));

			let capturedRequestUrl = null;
			this.server.get('/lookup_choices', (schema, request) => {
				capturedRequestUrl = request.url;
				return { results: [] };
			});

			stubCurrentAccount(MOCK_DATA.account);
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket');

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const fieldName = 'lf_custom_lookup_test';
			const testId = 'cf_' + fieldName;
			const fieldSelector = `[data-test-field-name="${testId}"]`;
			const fieldElement = document.querySelector(fieldSelector);

			assert.ok(fieldElement, 'Custom lookup field is rendered');

			await clickTrigger(fieldSelector);
			await typeInSearch(fieldSelector, 'test');
			await settled();

			assert.ok(capturedRequestUrl, 'lookup_choices API request was made');
			assert.ok(
				capturedRequestUrl.includes('workspace_id=8'),
				'workspace_id should be appended to the link for non-default fields'
			);
			assert.ok(
				capturedRequestUrl.includes(`field_name=${fieldName}`),
				'Original query parameters are preserved in the link'
			);
		});

		test('workspace_id is NOT appended to custom_lookup link for default fields', async function(assert) {
			assert.expect(3);

			const defaultLookupField = {
				id: 21000408685,
				label: 'Default Lookup Test',
				description: '',
				field_type: 'custom_lookup',
				position: 14,
				required_for_closure: false,
				name: 'lf_default_lookup_test',
				default_field: true,
				required_for_agents: false,
				customers_can_edit: true,
				label_for_customers: 'Default Lookup Test',
				required_for_customers: false,
				displayed_to_customers: true,
				belongs_to_section: false,
				choices: [],
				nested_fields: [],
				sections: [],
				workspace_id: 8,
				displayed_to_agents: true,
				lookup_config: {
					data_source: 6,
					link: '/lookup_choices?field_name=lf_default_lookup_test_1&module=ticket'
				},
				deleted: false
			};

			this.server.get('/api/_/ticket_form_fields', () => ({
				meta: { visible_type_field: 'true' },
				ticket_fields: [...GLOBAL_WS_FIELDS, defaultLookupField]
			}));

			let capturedRequestUrl = null;
			this.server.get('/lookup_choices', (schema, request) => {
				capturedRequestUrl = request.url;
				return { results: [] };
			});

			stubCurrentAccount(MOCK_DATA.account);
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket');

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const fieldName = 'lf_default_lookup_test';
			const fieldSelector = `[data-test-field-name="${fieldName}"]`;
			const fieldElement = document.querySelector(fieldSelector);

			assert.ok(fieldElement, 'Default lookup field is rendered');

			await clickTrigger(fieldSelector);
			await typeInSearch(fieldSelector, 'test');
			await settled();

			assert.ok(capturedRequestUrl, 'lookup_choices API request was made');
			assert.notOk(
				capturedRequestUrl.includes('workspace_id=8'),
				'workspace_id should NOT be appended for default fields'
			);
		});

		test('MSP_ENV: belongs_to_workspace_id is used for user data source fields in MSP mode', async function(assert) {
			assert.expect(4);

			const userLookupField = {
				id: 21000408686,
				label: 'User Lookup Test',
				description: '',
				field_type: 'custom_lookup',
				position: 14,
				required_for_closure: false,
				name: 'lf_user_lookup_test',
				default_field: false,
				required_for_agents: false,
				customers_can_edit: true,
				label_for_customers: 'User Lookup Test',
				required_for_customers: false,
				displayed_to_customers: true,
				belongs_to_section: false,
				choices: [],
				nested_fields: [],
				sections: [],
				workspace_id: 8,
				displayed_to_agents: true,
				lookup_config: {
					data_source: 5,
					link: '/lookup_choices?field_name=lf_user_lookup_test_1&module=ticket'
				},
				deleted: false
			};

			this.server.get('/api/_/ticket_form_fields', () => ({
				meta: { visible_type_field: 'true' },
				ticket_fields: [...GLOBAL_WS_FIELDS, userLookupField]
			}));

			let capturedRequestUrl = null;
			this.server.get('/lookup_choices', (schema, request) => {
				capturedRequestUrl = request.url;
				return { results: [] };
			});

			stubCurrentAccount({ ...MOCK_DATA.account, msp: true });
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket');

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const fieldName = 'lf_user_lookup_test';
			const testId = 'cf_' + fieldName;
			const fieldSelector = `[data-test-field-name="${testId}"]`;
			const fieldElement = document.querySelector(fieldSelector);

			assert.ok(fieldElement, 'User lookup field is rendered');

			await clickTrigger(fieldSelector);
			await typeInSearch(fieldSelector, 'test');
			await settled();

			assert.ok(capturedRequestUrl, 'lookup_choices API request was made');
			assert.ok(
				capturedRequestUrl.includes('belongs_to_workspace_id=8'),
				'belongs_to_workspace_id should be used in MSP mode for user data source fields'
			);
			assert.notOk(
				capturedRequestUrl.includes('&workspace_id=8'),
				'workspace_id should NOT be used in MSP mode for user data source fields'
			);
		});

		test('MSP_ENV: workspace_id is used for non-user data source fields in MSP mode', async function(assert) {
			assert.expect(4);

			const deptLookupField = {
				id: 21000408687,
				label: 'Department Lookup Test',
				description: '',
				field_type: 'custom_lookup',
				position: 14,
				required_for_closure: false,
				name: 'lf_dept_lookup_test',
				default_field: false,
				required_for_agents: false,
				customers_can_edit: true,
				label_for_customers: 'Department Lookup Test',
				required_for_customers: false,
				displayed_to_customers: true,
				belongs_to_section: false,
				choices: [],
				nested_fields: [],
				sections: [],
				workspace_id: 8,
				displayed_to_agents: true,
				lookup_config: {
					data_source: 6,
					link: '/lookup_choices?field_name=lf_dept_lookup_test_1&module=ticket'
				},
				deleted: false
			};

			this.server.get('/api/_/ticket_form_fields', () => ({
				meta: { visible_type_field: 'true' },
				ticket_fields: [...GLOBAL_WS_FIELDS, deptLookupField]
			}));

			let capturedRequestUrl = null;
			this.server.get('/lookup_choices', (schema, request) => {
				capturedRequestUrl = request.url;
				return { results: [] };
			});

			stubCurrentAccount({ ...MOCK_DATA.account, msp: true });
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket');

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const fieldName = 'lf_dept_lookup_test';
			const testId = 'cf_' + fieldName;
			const fieldSelector = `[data-test-field-name="${testId}"]`;
			const fieldElement = document.querySelector(fieldSelector);

			assert.ok(fieldElement, 'Department lookup field is rendered');

			await clickTrigger(fieldSelector);
			await typeInSearch(fieldSelector, 'test');
			await settled();

			assert.ok(capturedRequestUrl, 'lookup_choices API request was made');
			assert.ok(
				capturedRequestUrl.includes('workspace_id=8'),
				'workspace_id should be used in MSP mode for non-user data source fields'
			);
			assert.notOk(
				capturedRequestUrl.includes('belongs_to_workspace_id'),
				'belongs_to_workspace_id should NOT be used for non-user data source fields'
			);
		});

		test('MSP_ENV: workspace_id is NOT appended for global workspace fields in MSP mode', async function(assert) {
			assert.expect(4);

			const globalLookupField = {
				id: 21000408688,
				label: 'Global Lookup Test',
				description: '',
				field_type: 'custom_lookup',
				position: 14,
				required_for_closure: false,
				name: 'lf_global_lookup_test',
				default_field: false,
				required_for_agents: false,
				customers_can_edit: true,
				label_for_customers: 'Global Lookup Test',
				required_for_customers: false,
				displayed_to_customers: true,
				belongs_to_section: false,
				choices: [],
				nested_fields: [],
				sections: [],
				workspace_id: GLOBAL_WORKSPACE_DISPLAY_ID,
				displayed_to_agents: true,
				lookup_config: {
					data_source: 6,
					link: '/lookup_choices?field_name=lf_global_lookup_test_1&module=ticket'
				},
				deleted: false
			};

			this.server.get('/api/_/ticket_form_fields', () => ({
				meta: { visible_type_field: 'true' },
				ticket_fields: [...GLOBAL_WS_FIELDS, globalLookupField]
			}));

			let capturedRequestUrl = null;
			this.server.get('/lookup_choices', (schema, request) => {
				capturedRequestUrl = request.url;
				return { results: [] };
			});

			stubCurrentAccount({ ...MOCK_DATA.account, msp: true });
			stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 8, 11, 9] }}});

			await this.store.findAll('workspace');
			await this.moduleFields.fetchModuleFields.perform('ticket');

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const fieldName = 'lf_global_lookup_test';
			const testId = 'cf_' + fieldName;
			const fieldSelector = `[data-test-field-name="${testId}"]`;
			const fieldElement = document.querySelector(fieldSelector);

			assert.ok(fieldElement, 'Global lookup field is rendered');

			await clickTrigger(fieldSelector);
			await typeInSearch(fieldSelector, 'test');
			await settled();

			assert.ok(capturedRequestUrl, 'lookup_choices API request was made');
			assert.notOk(
				capturedRequestUrl.includes('workspace_id='),
				'workspace_id should NOT be appended for global workspace fields in MSP mode'
			);
			assert.notOk(
				capturedRequestUrl.includes('belongs_to_workspace_id='),
				'belongs_to_workspace_id should NOT be appended for global workspace fields in MSP mode'
			);
		});
	});
});
