import sinon from 'sinon';
import { module, test } from 'qunit';
import window from 'ember-window-mock';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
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

import changeTableHeaders from 'freshservice/mirage/fixtures/change-table-headers';

async function renderComponent(){
	await render(hbs`<ModuleChanges::List
			@modelParams				  = {{this.model.params}}
			@modelView 						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);
}

const TEST_USER = {
	isAdmin: true,
	privileges: ['manage_agents', 'view_changes', 'edit_changes'],
	starred_change_filters: [],
    preferences: { change_ui_preference: 'table', shortcuts_enabled: true }
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management']
};

const ESM_TEST_USER = {
	...TEST_USER,
	userData: {
		privileged_workspaces: {
			view_changes: [1, 2, 3, 4],
			edit_changes: [1, 2, 3, 4]
		}
	}
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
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


module('Integration | Component | module-changes/list/component', function (hooks) {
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
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('changes');
		this.server.loadFixtures('change-filters');

		clearStorages();
	});

	/* ----------------------- */
	/* 1. View related cases   */
	/* ----------------------- */

	// 1.1
	test(`Should able to create view in change list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectSingle('status', 0); // Status = 'Open'
		await TcprList.clickPriorityCBUrgentChoice();
		await FormFields.selectSingle('created_at', 14); //select time-range option
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView(); // Save as new view
		await TcprList.viewSaveAsFormSubmitBtn(); // Save as new view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in change list page');
	});

	// 1.2
	test(`Should able to update view in change list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('change-filter', '34');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectSingle('status', 0); // Status = 'Open'
		await TcprList.clickPriorityCBUrgentChoice();
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.updateView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')), 'Updated the view in change list page');
	});

	// 1.3
	test(`Should able to delete view in change list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('change-filter', '34');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
		await TcprList.deleteView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.deleted')), 'Delete the view in change list page');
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
		const defaultFilterView = await this.store.findRecord('change-filter', 'all');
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
	test(`Should able to create a view which is inaccessible to an user in change list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		this.server.post('/api/_/change-filters', (schema, request) => {
			const filterData = JSON.parse(request.requestBody);
			return schema.create('change-filter', { ...filterData, visibility: 2, id: 4 }); // group agents visibility
		});

		const failureFlashSpy = spyFlashMessage('danger');
		await renderComponent();

		await FormFields.selectSingle('status', 0); // Status = 'Open'
		await FormFields.selectSingle('created_at', 1); //select any option
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView(); // Save as new view

		let agentGroupOption = document.querySelectorAll('[data-test-field-name="visibility"] .form-field')[2];
		await click(agentGroupOption.querySelector('input'));

		await FormFields.selectSingle('groupId', 1);
		await TcprList.viewSaveAsFormSubmitBtn();
		assert.ok(failureFlashSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')), 'Created new view in change list page');
	});

	// 1.6
	test(`Should able to view custom filter in change list page`, async function (assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		};

		this.server.get('/api/_/change-filters/:id', () => {
			return {
				change_filter: {
					id: 38,
					name: 'Custom filter',
					created_at: '2021-03-07T18:00:28+05:30',
					updated_at: '2021-03-07T18:00:28+05:30',
					default: false,
					visibility: 3,
					user_id: 10,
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
							value: ["test"],
							type: "custom_field"
						}
					],
					meta: {
						requester_id: [
							{
								deleted: false,
								id: 1,
								name: "Support"
							}
						]
					}
				}
			};
		});

		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('change-filter', '38');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(FormFields.getPSMultiSelectTextsByName('requester_id'), `Support (${this.intl.t('fs.common.me')})`);
		assert.ok(FormFields.isCheckBoxChecked('cf_custom_dropdown', 'test'));
	});

	// 1.7
	test('Should be able to perform export changes action', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let successToastrSpy = spyFlashMessage('success');
		await TcprList.openExportModal();
		assert.ok(ExportModal.form.exists, 'Change export modal opened');
		await ExportModal.form.performExport();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.common.export_fields.success_msg')), 'Changes has been exported successfully');
	});

	// 1.8
	test('Should be able to perform bulk unwatch action on 1 selected change', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let successToastrSpy = spyFlashMessage('success');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_single_shortly.change', { count: 1 })), '1 release will be removed from the watch-list shortly');
	});

	// 1.9
	test('Should be able to perform bulk unwatch action on 2 selected change', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'monitored_by');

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
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_multiple_shortly.changes', { count: 2 })), '2 changes will be removed from the watch-list shortly');
	});

	// 1.10
	test('Page should throw a failure toaster when bulk unwatch API returns 500', async function (assert) {
		const stub = sinon.stub();

		this.server.put('/api/_/changes/unwatch-multiple', null, 500);

		const defaultFilterView = await this.store.findRecord('change-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let failureToastrSpy = spyFlashMessage('danger');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Unable to unwatch selected changes');
	});

	/* ----------------------- */
	/* 2. Table-related Cases  */
	/* ----------------------- */

	// 2.1
	test('Empty state check for when no change is returned', async function (assert) {
		const stub = sinon.stub();

		this.server.get('/api/_/changes', {
			'changes': [],
			'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
		}); // empty state response

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');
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
	test('Should able to edit status, priority & assign-to dropdown in change table', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'Open');
		assert.ok(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Low');
		assert.ok(FormFields.getBasicDropdownSelectedText('agent-group'), 'None');

		await FormFields.selectBasicDropdownByClassName('status-list-trigger', 'Planning');
		assert.equal(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'Planning');

		await FormFields.selectBasicDropdownByClassName('priority-list-trigger', 'Urgent');
		assert.equal(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Urgent');

		await FormFields.selectBasicDropdownByClassName('agent-group-trigger', 'Thomas');
		let assignToValue = FormFields.getBasicDropdownSelectedText('agent-group')
		assert.ok(assignToValue.includes('Thomas'));
	});

	// 2.3 Business Agent scenario
	test('Should not show business agents in the change list filter pane', async function (assert) {
		await this.store.findAll('workspace');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let agentChoice = document.querySelector('[data-test-field-name="agent_id"] [labeltext="Agent One"]')
		assert.notOk(agentChoice, 'Business agent not shown in agent dropdown change list filter pane');
	});

	// 2.4 Load table headers from cache
	test('should render table headers from localStorage data', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		window.localStorage.setItem('changesListTableHeaders::1::1', jsonStringify(changeTableHeaders));

		await renderComponent();

		assert.ok(TcprList.table.numTableHeaderColumn, 'table headers are loaded successfully from localStorage');
	});


	/* ----------------------- */
	/* 3. Error Case scenarios */
	/* ----------------------- */

	// 3.1
	test('In ESM account, page should throw a failure toaster when table headers API returns 404', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;

		this.server.get('/api/_/changes/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');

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

		this.server.get('/api/_/changes/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.failure.table_headers_fetch')), 'Failure toastr message is displayed as expected');
	});

	/* 4. Advanced filter cases */

	test('Check if count API call is reduced when change filters v2 is enabled in the account', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT
		});

		const stub = sinon.stub();
		let APIRequestCount = 0;

		this.server.get('/api/_/changes', () => {
			APIRequestCount++;
			return {
				changes: [],
				meta: {
					has_next: true,
					count: 2
				},
			}
		});

		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(APIRequestCount, 1, 'Count API call is reduced with change filters v2 feature');
	});

	test('Should show move in change list page', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_changes: [1, 2, 3, 4],
					edit_changes: [1, 2, 3, 4],
					create_changes: [1, 2, 3, 4]
				}
			},
			privileges: ['manage_agents', 'view_changes', 'edit_changes', 'move_changes']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.notOk(TcprList.bulkActions.disabledMoveEntity('change').get(), 'Move action is enabled');
	});

	test('Should show move in disabled state if move_changes privilege is not present', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_changes: [1, 2, 3, 4],
					edit_changes: [1, 2, 3, 4],
					create_changes: [1, 2, 3, 4]
				}
			},
			privileges: ['manage_agents', 'view_changes', 'edit_changes']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'my_open');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.ok(TcprList.bulkActions.disabledMoveEntity('change').get(), 'Move action is disabled');
	});

	test('Check sort enhancements when change filters v2 is enabled in the account', async function (assert) {
		this.server.loadFixtures('maintenance-windows');

		stubCurrentAccount({
			...TEST_ACCOUNT
		});

		const stub = sinon.stub();
		const filterWithMaintenanceWindow = await this.store.findRecord('change-filter', '39');
		this.setProperties({
			model: { view: filterWithMaintenanceWindow, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(TcprList.viewTable.isMaintenanceWindowHeaderSortable, 'Maintenance window field is present in table header and is sortable');
		assert.ok(TcprList.viewTable.isRequesterLocationHeaderSortable, 'Requester Location field is present in table header and is sortable');
		assert.equal(TcprList.viewTable.maintenanceWindowCellContent.objectAt(0).text, 'Change Window 1' , 'Maintenance window value is present in the table');
		assert.equal(TcprList.viewTable.requesterLocationCellContent.objectAt(0).text, 'India', 'Requester Location value is present in the table');

		await TcprList.table.clickSortDropdown();
		await settled();
		assert.ok(TcprList.table.sortDropdownHasSearchBox, 'Sort dropdown is searchable');
	});

	test('Change Table per page dropdown checks', async function (assert) {
		assert.expect(9);

		stubCurrentUser({
				...TEST_USER,
				userData: {
						preferences: {
								per_page_count: 30
						},
				}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT });

		this.set('currentUser', this.owner.lookup('service:current-user'));
		this.server.put('/api/_/agents/:id/entity-per-page', {}, 200);
		// Create random change data with both requester and agent mapped to each
		this.server.createList('change', 90, { status: 2, source: 2, priority: 2 });

		const stub = sinon.stub();
		const paginationCallbackSpy = sinon.spy();

		const defaultFilterView = await this.store.findRecord('change-filter', 'all');

		// changing `orderBy` and `order_by` params from model view and model params to avoid some certain conditions and make this scenario pass
		defaultFilterView.set('orderBy', undefined);

		this.setProperties({
				model: { view: defaultFilterView, params: { ...DEFAULT_PARAMS, order_by: undefined } },
				updateIndexPage: paginationCallbackSpy,
				resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		assert.equal(TcprList.table.numTableRows, 30, '30 changes are rendered by default');

		const DROPDOWN_TRIGGER = '.pagination-count .ember-basic-dropdown-trigger';
		const DROPDOWN_LIST_ITEM = '.pagination-count .ember-basic-dropdown-content ul li';
		const TABLE_PER_PAGE_DROPDOWN = [30, 50, 80, 100];

		assert
				.dom('[data-test-id="update-per-page"]')
				.hasText(this.intl.t('fs.common.showing_per_page', { "count": 30 }));

		// Open dropdown
		await click(DROPDOWN_TRIGGER);

		assert
				.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
				.exists({ count: TABLE_PER_PAGE_DROPDOWN.length });
		assert
				.dom(`${DROPDOWN_LIST_ITEM} > .basic-dropdown-item`)
				.findElements()
				.forEach((el, i) => {
						const EXPECTED_TEXT = `${this.intl.t('fs.common.count_per_page', {count: TABLE_PER_PAGE_DROPDOWN[i]})}`;
						assert.equal(
								el.innerText,
								EXPECTED_TEXT,
								`Dropdown content is '${EXPECTED_TEXT}' as expected`
						);
				});

		// Select per_page = 80
		await click(`[data-test-perpage="80"]`);

		assert.equal(this.currentUser.perPageCount, 80, 'user per_page_count preference is set to 80');
		assert.ok(paginationCallbackSpy.calledWithMatch({ page: 1, per_page: 80 }, {}), 'Url params are updated with page 1 as default when per page count is modified and per page is set to 80');
	});


	test('Check if user preference takes precedence over queryParams', async function (assert) {
		stubCurrentUser({
				...TEST_USER,
				userData: {
						preferences: {
								per_page_count: 50
						},
				}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT });

		const stub = sinon.stub();
		const paginationCallbackSpy = sinon.spy();

		const defaultFilterView = await this.store.findRecord('change-filter', 'all');

		this.setProperties({
				model: { view: defaultFilterView, params: { ...DEFAULT_PARAMS} },
				updateIndexPage: paginationCallbackSpy,
				resetViewQueryParams: stub
		});

		const allChangesViewData = {
			'changesListPageParams::1::1': JSON.stringify({ page: 1, per_page: 80 }),
		};
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allChangesViewData));

		// Act
		await renderComponent();

		assert.ok(paginationCallbackSpy.calledWithMatch({ per_page: 50 }, {}), 'User preference takes priority over page params');

	});

	test('Check if table config takes precedence over queryParams when use preference is not present', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT });

		const stub = sinon.stub();
		const paginationCallbackSpy = sinon.spy();

		const defaultFilterView = await this.store.findRecord('change-filter', 'all');

		this.setProperties({
				model: { view: defaultFilterView, params: { ...DEFAULT_PARAMS} },
				updateIndexPage: paginationCallbackSpy,
				resetViewQueryParams: stub
		});

		const allChangesViewData = {
			'changesListPageParams::1::1': JSON.stringify({ page: 1, per_page: 80 }),
		};
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allChangesViewData));

		// Act
		await renderComponent();

		assert.ok(paginationCallbackSpy.calledWithMatch({ per_page: 30 }, {}), 'User preference takes priority over page params');

	});

	test('openBulkActionsFailedEntityModal is triggered when clicking hyperlink in partial failure flash message for change module', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			features: ['business_rules', 'itil_modules'],
		});
		stubCurrentUser({
			...ESM_TEST_USER,
			userData: {
				privileged_workspaces: {
					view_changes: [1, 2, 3, 4],
					edit_changes: [1, 2, 3, 4],
					create_changes: [1, 2, 3]
				}
			},
			privileges: ['manage_agents', 'create_changes', 'view_changes', 'edit_changes', 'move_changes']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('change-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Mock APIs for MoveFormFields component (used by AlterWorkspace)
		this.server.get('/api/_/change_form_fields', () => ({
			change_fields: [{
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
		this.server.put('/api/_/changes/move-workspace', () => ({
			success: 'partial',
			errors: [{ ids: [1, 2] }]
		}), 200);

		// Render with AppToaster to show flash messages
		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleChanges::List
				@modelParams={{this.model.params}}
				@modelView={{this.model.view}}
				@updateIndexPage={{this.updateIndexPage}}
				@resetViewQueryParams={{this.resetViewQueryParams}}
			/>
		`);

		await TcprList.selectAll();
		await click('[data-test-id="move-change-workspace-btn"]');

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
