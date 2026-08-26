import sinon from 'sinon';
import { module, test, skip } from 'qunit';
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
import releaseTableHeaders from 'freshservice/mirage/fixtures/release-table-headers';

async function renderComponent(){
	await render(hbs`<ModuleReleases::List
			@modelParams				  = {{this.model.params}}
			@modelView 						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);
}

const TEST_USER = {
	isAdmin: true,
	privileges: ['manage_agents', 'view_releases', 'edit_releases'],
	starred_release_filters: [],
    preferences: { release_ui_preference: 'table', shortcuts_enabled: true }
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: []
};

const ESM_TEST_USER = {
	...TEST_USER,
	userData: {
		privileged_workspaces: {
			view_releases: [8, 11, 9, 12, 23],
			edit_releases: [8, 11, 9, 12, 23]
		}
	}
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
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


module('Integration | Component | module-releases/list/component', function (hooks) {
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
		this.server.loadFixtures('releases');
		this.server.loadFixtures('release-filters');

		clearStorages();
	});

	/* ----------------------- */
	/* 1. View related cases   */
	/* ----------------------- */

	// 1.1
	test(`Should able to create view in release list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('release-filter', 'all');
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

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in release list page');
	});

	// 1.2
	test(`Should able to update view in release list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('release-filter', '34');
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

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')), 'Updated the view in release list page');
	});

	// 1.3
	test(`Should able to delete view in release list page`, async function (assert) {
		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('release-filter', '34');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
		await TcprList.deleteView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.deleted')), 'Delete the view in release list page');
	});

	test('Should show move in release list page', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_releases: [8, 11, 9, 12, 23],
					edit_releases: [8, 11, 9, 12, 23],
					create_releases: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_releases', 'view_releases', 'edit_releases', 'move_releases']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('release-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.notOk(TcprList.bulkActions.disabledMoveEntity('release').get(), 'Move action is enabled');
	});

	test('Should show move in disabled state if move_releases privilege is not present', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					view_releases: [8, 11, 9, 12, 23],
					edit_releases: [8, 11, 9, 12, 23],
					create_releases: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_releases', 'view_releases', 'edit_releases']
		});

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('release-filter', 'all');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await TcprList.selectAll();
		assert.ok(TcprList.bulkActions.disabledMoveEntity('release').get(), 'Move action is disabled');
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
		const defaultFilterView = await this.store.findRecord('release-filter', 'all');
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
	test(`Should able to create a view which is inaccessible to an user in release list page`, async function (assert) {
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('release-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		this.server.post('/api/_/release-filters', (schema, request) => {
			const filterData = JSON.parse(request.requestBody);
			return schema.create('release-filter', { ...filterData, visibility: 2, id: 4 }); // group agents visibility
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
		assert.ok(failureFlashSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')), 'Created new view in release list page');
	});

	// 1.6
	test(`Should able to view custom filter in release list page`, async function (assert) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			skipFields: ['requester'],
			overrideFieldConfig: {
				custom_dropdown: { choices: [{ id: 1, value: 'test', label: 'test', display_id: 1 }] }
			}
		}

		this.server.get('/api/_/release-filters/:id', () => {
			return {
				release_filter: {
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
		const customFilterView = await this.store.findRecord('release-filter', '38');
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
	test('Should be able to perform export releases action', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let successToastrSpy = spyFlashMessage('success');
		await TcprList.openExportModal();
		assert.ok(ExportModal.form.exists, 'Release export modal opened');
		await ExportModal.form.performExport();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.common.export_fields.success_msg')), 'Releases has been exported successfully');
	});

	// 1.8
	test('Should be able to perform bulk unwatch action on 1 selected release', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let successToastrSpy = spyFlashMessage('success');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_single_shortly.release', { count: 1 })), '1 release will be removed from the watch-list shortly');
	});

	// 1.9
	test('Should be able to perform bulk unwatch action on 2 selected release', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'monitored_by');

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
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.bulk_actions.unwatch_entities_multiple_shortly.releases', { count: 2 })), '2 releases will be removed from the watch-list shortly');
	});

	// 1.10
	test('Page should throw a failure toaster when bulk unwatch API returns 500', async function (assert) {
		const stub = sinon.stub();

		this.server.put('/api/_/releases/unwatch-multiple', null, 500);

		const defaultFilterView = await this.store.findRecord('release-filter', 'monitored_by');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		let failureToastrSpy = spyFlashMessage('danger');
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.unwatchEntity();
		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Unable to unwatch selected releases');
	});

	/* ----------------------- */
	/* 2. Table-related Cases  */
	/* ----------------------- */

	// 2.1
	test('Empty state check for when no release is returned', async function (assert) {
		const stub = sinon.stub();

		this.server.get('/api/_/releases', {
			'releases': [],
			'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
		}); // empty state response

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');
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
	test('Should able to edit status, priority & assign-to dropdown in release table', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'Open');
		assert.ok(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Low');
		assert.ok(FormFields.getBasicDropdownSelectedText('agent-group'), 'None');

		await FormFields.selectBasicDropdownByClassName('status-list-trigger', 'In Progress');
		assert.equal(FormFields.getBasicDropdownSelectedText('status-dropdown'), 'In Progress');

		await FormFields.selectBasicDropdownByClassName('priority-list-trigger', 'Urgent');
		assert.equal(FormFields.getBasicDropdownSelectedText('priority-dropdown'), 'Urgent');

		await FormFields.selectBasicDropdownByClassName('agent-group-trigger', 'Thomas');
		let assignToValue = FormFields.getBasicDropdownSelectedText('agent-group')
		assert.ok(assignToValue.includes('Thomas'));
	});

	// 2.3 Business Agent scenario
	test('Should not show business agents in the release list filter pane', async function (assert) {
		await this.store.findAll('workspace');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);

		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		let agentChoice = document.querySelector('[data-test-field-name="agent_id"] [labeltext="Agent One"]')
		assert.notOk(agentChoice, 'Business agent not shown in agent dropdown release list filter pane');
	});

	// 2.4 Load table headers from cache
	test('should render table headers from localStorage data', async function (assert) {
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		window.localStorage.setItem('releasesListTableHeaders::1::1', jsonStringify(releaseTableHeaders));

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

		this.server.get('/api/_/releases/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		const stub = sinon.stub();

		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');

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

		this.server.get('/api/_/releases/headers', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('release-filter', 'my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.tcpr_common.failure.table_headers_fetch')), 'Failure toastr message is displayed as expected');
	});

	/* ----------------------- */
	/* 4. Advanced Filters */
	/* ----------------------- */

	// 4.1, Per page feature
	test('Release Table per page dropdown checks', async function (assert) {
		assert.expect(9);

		stubCurrentUser({
				...TEST_USER,
				userData: {
						preferences: {
								per_page_count: 30
						},
				}
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: [] });

		this.set('currentUser', this.owner.lookup('service:current-user'));
		this.server.put('/api/_/agents/:id/entity-per-page', {}, 200);
		// Create random release data with both requester and agent mapped to each
		this.server.createList('release', 90, { status: 2, source: 2, priority: 2 });

		const stub = sinon.stub();
		const paginationCallbackSpy = sinon.spy();

		const defaultFilterView = await this.store.findRecord('release-filter', 'all');

		// changing `orderBy` and `order_by` params from model view and model params to avoid some certain conditions and make this scenario pass
		defaultFilterView.set('orderBy', undefined);

		this.setProperties({
				model: { view: defaultFilterView, params: { ...DEFAULT_PARAMS, order_by: undefined } },
				updateIndexPage: paginationCallbackSpy,
				resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		assert.equal(TcprList.table.numTableRows, 30, '30 releases are rendered by default');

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
});
