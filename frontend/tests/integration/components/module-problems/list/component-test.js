import sinon from 'sinon';
import { module, test } from 'qunit';
import window from 'ember-window-mock';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { jsonStringify  } from 'freshservice/utils/common';
import { setProperties } from '@ember/object';

// Libs
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import errorResponses from 'freshservice/tests/lib/error-responses';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

// Page Objects
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import ExportModal from 'freshservice/tests/pages/components/ui-components/export-module-fields/export-module-fields';

// Fixtures
import problemTableHeaders from 'freshservice/mirage/fixtures/problem-table-headers';

async function renderComponent(){
	await render(hbs`<ModuleProblems::List
			@modelParams				  = {{this.model.params}}
			@modelView 						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);
}

const TEST_USER = {
	isAdmin: true, 
	privileges: ['manage_agents', 'view_problems', 'edit_problems'],
	starred_problem_filters: [],
  preferences: { problem_ui_preference: 'table', shortcuts_enabled: true }
};

const TEST_ACCOUNT = {
	features: ['itil_modules', 'workload_management'],
	temp_features: []
};

const ESM_TEST_USER = {
	...TEST_USER,
	userData: {
		privileged_workspaces: {
			view_problems: [8, 11, 9, 12, 23],
			edit_problems: [8, 11, 9, 12, 23],
		}
	}
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules', 'workload_management'],
	temp_features: [],
	isSingleWsMode: false,
	isMultiWorkspaceMode: true
};

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'new_and_my_open',
};

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

module('Integration | Component | module-problems/list/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.store = this.owner.lookup('service:store');
		this.owner.lookup('service:moment').setLocale('en');

		// Prepare data for the page
		this.server.loadFixtures('problems');
		this.server.loadFixtures('problem-filters');

		clearStorages();
	});

	/* ----------------------- */
	/* 1. View related cases   */
	/* ----------------------- */

	// 1.1
	test(`Should able to create view in problem list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await TcprList.clickStatusCBOpenChoice();
		await TcprList.clickPriorityCBUrgentChoice();
		await FormFields.selectSingle('created_at', 14); //select time-range option
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView(); // Save as new view
		await TcprList.viewSaveAsFormSubmitBtn(); // Save as new view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in problem list page');
	});

	// 1.2
	test(`Should able to update view in problem list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('problem-filter', '34');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await TcprList.clickStatusCBOpenChoice();
		await TcprList.clickPriorityCBUrgentChoice();
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.updateView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')), 'Updated the view in problem list page');
	});

	// 1.3
	test(`Should able to delete view in problem list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('problem-filter', '34');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
		await TcprList.deleteView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.deleted')), 'Delete the view in problem list page');
	});

	test('Should show move in problem list page', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_problems: [8, 11, 9, 12, 23],
					edit_problems: [8, 11, 9, 12, 23],
					create_problems: [8,11,9]
				}
			},
			privileges: ['manage_agents', 'view_problems', 'edit_problems', 'move_problems']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.notOk(TcprList.bulkActions.disabledMoveEntity('problem').get(), 'Move action is enabled');
	});

	test('Should show move in disabled state if move_problems privilege is not present', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_problems: [8, 11, 9, 12, 23],
					edit_problems: [8, 11, 9, 12, 23],
					create_problems: [8, 11, 9]
				}
			},
			privileges: ['manage_agents', 'view_problems', 'edit_problems']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.ok(TcprList.bulkActions.disabledMoveEntity('problem').get(), 'Move action is disabled');
	});

	// 1.4
	test('Multi workspace mode is enabled & should re-render that workspace fields in view query form', async function(assert) {
		let overrideFieldConfig = {
			workspace_id: { choices: [{ id: -1, name: this.intl.t('fs.common.all_workspaces') }] }
		}

		this.server.fieldsConfig = { overrideFieldConfig };
		
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(TcprList.workspaceSelectionShown, 'Workspace filter options are displayed for ESM enabled accounts');

		this.server.fieldsConfig = { overrideFieldConfig };

		await FormFields.selectSingle('workspace_id', '0');
		assert.equal(TcprList.selectedWorkspace, this.intl.t('fs.common.all_workspaces'), 'Common option to filter all workspaces is shown');
	});

	// 1.5
	test(`Should able to create a view which is inaccessible to an user in problem list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		this.server.post('/api/_/problem-filters', (schema, request) => {
			const filterData = JSON.parse(request.requestBody);
			return schema.create('problem-filter', { ...filterData, visibility: 2, id: 4 }); // group agents visibility
		});

		const failureFlashSpy = spyFlashMessage('danger');
		await renderComponent();

		await TcprList.clickStatusCBOpenChoice();
		await FormFields.selectSingle('created_at', 1); //select any option
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView(); // Save as new view

		let agentGroupOption = document.querySelectorAll('[data-test-field-name="visibility"] .form-field')[2];
		await click(agentGroupOption.querySelector('input'));

		await FormFields.selectSingle('groupId', 1);
		await TcprList.viewSaveAsFormSubmitBtn();
		assert.ok(failureFlashSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')), 'Created new view in problem list page');
	});

	// 1.6
	test(`Should able to view custom filter in problem list page`, async function (assert) {
		this.server.fieldsConfig = { 
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		};

		this.server.get('/api/_/problem-filters/:id', () => {
			return {
				problem_filter: {
					id: 36,
					name: 'Custom filter',
					created_at: '2021-03-07T18:00:28+05:30',
					updated_at: '2021-03-07T18:00:28+05:30',
					default: false,
					visibility: 3,
					user_id: 1,
					group_id: null,
					query_hash: [
						{
							condition: "created_at",
							operator: "is_greater_than",
							value: {
								"from": "2023-06-13T00:00:00-04:00",
								"to": "2023-07-13T00:00:00-04:00"
							},
							type: "default"
						},
						{
							condition: "requester_id",
							operator: "is_in",
							value: [
								"1"
							],
							type: "default"
						},
						{
							condition: "custom_dropdown",
							operator: "is_in",
							value: [
								"test"
							],
							type: "custom_field"
						}
					],
					meta: {
						requester_id: [
							{
								deleted: false,
								id: 1,
								name: "Support"
							},
							{
								deleted: true,
								id: 2,
								name: "Test"
							}
						]
					}
				}
			};
		});

		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('problem-filter', '36');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(FormFields.getPSMultiSelectTextsByName('requester_id'), `Support (${this.intl.t('fs.common.me')}),Test (t:fs.common.deactivated:())`);
		assert.ok(FormFields.isCheckBoxChecked('cf_custom_dropdown', 'test'));
	});

	// 1.7
	test('Should be able to perform export problems action', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let successToastrSpy = spyFlashMessage('success');
		await TcprList.openExportModal();
		assert.ok(ExportModal.form.exists, 'Problem export modal opened');
		await ExportModal.form.performExport();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.common.export_fields.success_msg')), 'Problems has been exported successfully');
	});

	test('Should be able to perform bulk unwatch action on 1 selected problem', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let successToastrSpy = spyFlashMessage('success');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_single.problem', { count: 1 })), '1 Problem unwatched successfully');
	});

	test('Should be able to perform bulk unwatch action on 2 selected problem', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let successToastrSpy = spyFlashMessage('success');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_multiple.problems', { count: 2 })), '2 Problems unwatched successfully');
	});

	test('Page should throw a failure toaster when bulk unwatch API returns 500', async function (assert) {
		const stub = sinon.stub();

		this.server.put('/api/_/problems/unwatch-multiple', null, 500);

		const defaultFilterView = await this.store.findRecord('problem-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let failureToastrSpy = spyFlashMessage('danger');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Unable to unwatch selected problems');
	});

	/* ----------------------- */
	/* 2. Table-related Cases  */
	/* ----------------------- */

	// 2.1 Empty State
  test('Empty state check for when no problem is returned', async function (assert) {
		const stub = sinon.stub();

		this.server.get('/api/_/problems', {
      'problems': [],
      'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
    }); // empty state response

    const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
      model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.notOk(TcprList.table.tableExists, 'Table is not present as expected');
		assert.ok(TcprList.filterToggleExists, 'Filter toggle button exists as expected');
		assert.ok(TcprList.table.emptyStateExists, `Empty state appears as expected`);
	});

	// 2.2 Inline actions
	test('Should able to edit status, priority & assign-to dropdown in problem table', async function (assert) {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'Open');
		assert.ok(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Low');
		assert.ok(FormFields.getBasicDropdownSelectedText('agent-group'), 'None');

		await FormFields.selectBasicDropdownByClassName('status-list-trigger', 'Change Requested');
		assert.equal(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'Change Requested');

		await FormFields.selectBasicDropdownByClassName('priority-list-trigger', 'Urgent');
		assert.equal(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Urgent');

		await FormFields.selectBasicDropdownByClassName('agent-group-trigger', 'Thomas');
		let assignToValue = FormFields.getBasicDropdownSelectedText('agent-group')
		assert.ok(assignToValue.includes('Thomas'));
	});

	// 2.3 Business Agent scenario
	test('Should not show business agents in the problem list filter pane', async function (assert) {
		await this.store.findAll('workspace');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let agentChoice = document.querySelector('[data-test-field-name="agent_id"] [labeltext="Agent One"]')
		assert.notOk(agentChoice, 'Business agent not shown in agent dropdown problem list filter pane');
	});

	// 2.4 Load table headers from cache
	test('should render table headers from localStorage data', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		window.localStorage.setItem('problemsListTableHeaders::1::1', jsonStringify(problemTableHeaders));

		await renderComponent();

		assert.ok(TcprList.table.numTableHeaderColumn, 'table headers are loaded successfully from localStorage');
	});

	test('In NON-ESM account, should not show table headers when table headers API does not have any headers attr ', async function (assert) {
		this.server.get('/api/_/problems/headers', {
			'problem_headers': []
		}, 200);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(TcprList.table.numTableHeaderColumn,  0, 'table headers are not visible');
	});


	/* ----------------------- */
	/* 3. Error Case scenarios */
	/* ----------------------- */

	// 3.1
	test('In ESM account, page should throw a failure toaster when table headers API returns 404', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;

		this.server.get('/api/_/problems/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.failure.table_headers_fetch')), 'Failure toastr message is displayed as expected');
	});

	// 3.2
	test('In NON-ESM account, page should throw a failure toaster when table headers API returns 404', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;
		
		this.server.get('/api/_/problems/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.failure.table_headers_fetch')), 'Failure toastr message is displayed as expected');
	});


	test('AlterWorkspace modal renders for problem module', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			features: ['business_rules'],
			temp_features: []
		});
		stubCurrentUser({
			...ESM_TEST_USER,
			userData: {
				privileged_workspaces: {
					view_problems: [8, 11, 9, 12, 23],
					edit_problems: [8, 11, 9, 12, 23],
					create_problems: [8, 11, 9]
				}
			},
			privileges: ['manage_agents', 'create_problems', 'view_problems', 'edit_problems', 'move_problems']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		
		// Click move button to trigger hasMoveV2Enabled getter
		await click('[data-test-id="move-problem-workspace-btn"]');
		assert.dom('.move-entity-modal.move-problem-modal').exists('AlterWorkspace modal renders when hasMoveV2Enabled is true');
	});

	/**
	 * This test covers openBulkActionsFailedEntityModal action (line 34)
	 * Flow: Partial failure → Flash message with link → Click link → toggleErrorsModal callback → openBulkActionsFailedEntityModal
	 */
	test('openBulkActionsFailedEntityModal is triggered when clicking hyperlink in partial failure flash message for problem module', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			features: ['business_rules'],
			temp_features: ['itsm_problem_business_rule']
		});
		stubCurrentUser({
			...ESM_TEST_USER,
			userData: {
				privileged_workspaces: {
					view_problems: [8, 11, 9, 12, 23],
					edit_problems: [8, 11, 9, 12, 23],
					create_problems: [8, 11, 9]
				}
			},
			privileges: ['manage_agents', 'create_problems', 'view_problems', 'edit_problems', 'move_problems']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('problem-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Mock APIs for MoveFormFields component (used by AlterWorkspace)
		this.server.get('/api/_/problem_form_fields', () => ({
			problem_fields: [{
				id: 1,
				name: 'workspace_id',
				label: 'Workspace',
				field_type: 'default_workspace',
				position: 1,
				required_for_agents: true,
				displayed_to_agents: true,
				choices: []
			}]
		}));
		this.server.get('/api/_/business_rules', () => ({ business_rules: [] }));

		// API returns partial failure - this triggers handleMovePartialFailure
		this.server.put('/api/_/problems/move-workspace', () => ({
			success: 'partial',
			errors: [{ ids: [1, 2] }]
		}), 200);

		// Render with AppToaster to show flash messages
		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleProblems::List
				@modelParams={{this.model.params}}
				@modelView={{this.model.view}}
				@updateIndexPage={{this.updateIndexPage}}
				@resetViewQueryParams={{this.resetViewQueryParams}}
			/>
		`);

		await TcprList.selectAll();
		await click('[data-test-id="move-problem-workspace-btn"]');

		// MoveFormFields uses formserv-field-name attribute for workspace dropdown
		// Open the dropdown and select first workspace
		await click('.move-entity-modal .ember-basic-dropdown-trigger');
		await click('[data-ws-id]');

		// Submit move form - button is rendered via ember-wormhole to #move-form-submit
		await click('#move-form-submit button');

		// Click the hyperlink in flash message
		// This triggers: args.toggleErrorsModal → openBulkActionsFailedEntityModal → this.updateModal("bulkActionsFailedEntityModal", true)
		await click('.flash-message .hyperlink-btn');

		// Modal uses class 'bulk-actions-failed-modal' from @modalClassBindings in FailedItems template
		assert.dom('.bulk-actions-failed-modal').exists('Modal opens after clicking link - covers openBulkActionsFailedEntityModal');
	});

});
