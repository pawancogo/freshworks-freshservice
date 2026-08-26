import { module, test } from 'qunit';
import { currentURL, settled } from '@ember/test-helpers';
import resetStorages from 'ember-local-storage/test-support/reset-storage';

// setting hooks
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

// utils
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

// stubs
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import errorResponses from "freshservice/tests/lib/error-responses";

// pages
import AssetsList from 'freshservice/tests/pages/components/module-itam/list';
import { jsonStringify } from 'freshservice/utils/common';
import * as commonUtils from 'freshservice/utils/common';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';


const TEST_ACCOUNT_WITH_DEPT_SEARCH = {
	temp_features: ['cloud_inventory_enhancements'],
	features: ['cmdb', 'department_search'],
	isMultiWorkspaceMode: true,
};

const TEST_USER = {
	preferences: { shortcuts_enabled: true },
	privileges: ['view_ci'],
	userData: {
		privileged_workspaces: { view_ci: [8, 11, 9, 12, 23] }
	}
};

const TEST_USER_WITHOUT_PRIVILEGE = {
	privileges: []
};

const TEST_ACCOUNT = {
	temp_features: ['cloud_inventory_enhancements', 'itam_deprecated_cloud_actions', 'advanced_cloud_hierarchy_migration'],
	features: ['cmdb'],
	isMultiWorkspaceMode: true,
};

const TEST_USER_WITH_MANAGE_CI_PRIVILEGE = {
	preferences: { shortcuts_enabled: true },
	privileges: ['view_ci', 'manage_ci', 'delete_ci'],
}

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

const currentURLWithoutQParams = () => currentURL().split('?')[0];

const getQueryParam = (router, param) => {
	return router.currentRoute.queryParams[param];
};

const filterQueryHash = jsonStringify([
	{value: '0', condition: 'created_at', type: 'custom_field', operator: 'is_greater_than'},
	{value: '4', condition: 'asset_type', operator: 'is', type: 'default'},
	{value: ['1'], condition: 'impact', operator: 'is_in', type: 'default'},
	{value: ['1'], condition: 'location', operator: 'is_in', type: 'default'},
	{value: ['-1'], condition: 'department_id', type: 'custom_field', operator: 'is_in'},
	{value: [{
		id: '2',
		value: 'Test Team',
		name: 'Test Team',
		details: 'Test Team <test@freshservice.com>',
		email: 'test@freshservice.com'
	}], condition: 'requester', operator: 'is_in', type: 'default'},
	{value: '12', condition: 'workspace_id', operator: 'is', type: 'default'},
	{value: '2', condition: 'cost_246', type: 'custom_field', operator: 'is'},
	{value: 'is_greater_than', condition: 'cost_246_operator', type: 'custom_field', operator: 'is'},
]);

const applyFilterValues = async () => {
	await FormFields.autocompleteSelectMultiple('requester', 'Test', '1');
	await FormFields.selectSingle('workspace_id', '4');
	await FormFields.selectSingle('asset_type', '3');
	await FormFields.selectSingle('department_id', 'none');
	await FormFields.selectSingle('created_at', '0');
	await FormFields.selectSingle('location', '1');
	await FormFields.selectSingle('impact', '1');

	// number field
	await FormFields.selectSingle('cost_246_operator', '1');
	await AssetsList.fillCostField('2');
};


module('Acceptance | Component | module-itam | common | asset-list-view', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	// in on dashboard navigation, we are registering events to the dom elements.
	setupTranslations(hooks, {
		fs: {
			dashboard: {
				sample_dashboard: {
					preview_msg: 'This dashboard is built on sample data. Checkout <button id="preview_dashboard_video" class="btn-link">how it works</button> or <button id="dismiss_sample_db_banner" class="btn-link">dismiss</button> to view real data'
				}
			},
			common: {
				none: 'none'
			}
		}
	});

	let sinon;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		const userService = this.owner.lookup('service:currentUser'),
			store = this.owner.lookup('service:store');

		userService.getPrivilegedWorkspaces = () => {
			store.pushPayload({ 'workspace': workspaceListData.workspaces });
			return store.peekAll('workspace');
		};

		// Prepare data for the page
		this.server.createList('asset-type', 10, 'cloud');
		this.server.createList('asset', 35);
		clearStorages();
	});

    hooks.afterEach(function () {
		const store = this.owner.lookup('service:store');
		store.unloadAll('workspace');
		store.unloadAll('cloud-table-header');
		store.unloadAll('asset-type-field');
		store.unloadAll('asset-type');
		store.unloadAll('service-item');
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentUser');
	});

    test('Should redirect to dashboard, when accessing cloud assets list page without manage_ci privilege', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIVILEGE); // no priv

		await AssetsList.visitCloudListPage();

		assert.equal(currentURL(), '/dashboard/default', 'Redirect to dashboard page if user does not have privilege');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	test('should redirect to /cloud-assets/view/all when navigated via pjax', async function (assert) {
		await AssetsList.visitCloudListPage();
		assert.equal(currentURLWithoutQParams(), '/cloud-assets/view/all', 'Navigated from /cloud-assets to /cloud-assets/view/all');
		assert.equal(currentURLWithoutQParams(), '/cloud-assets/view/all', 'Navigated from /cloud-assets/view to /cloud-assets/view/all');
	});

	test('should redirect to default All cloud assets view then select all and row selection should be visible deleting 1 assets with success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		//await AssetsList.entityRow.objectAt(1).select();
		assert.dom('.bulk-action-section').exists();
		assert.dom('.select-all-btn').exists();
		assert.dom('[data-test-id="table-select-all"]').exists('Table select all element exists');
		assert.dom('[data-test-id="table-select-all"]  input#ui-component-check-box-input').exists('Input inside #table-select-all exists');
		//bulk delete section should be visible after row selection
		assert.dom('[data-test-id="delete-common-btn"]').doesNotExist()
		await AssetsList.entityRow.objectAt(0).select();
		assert.dom('[data-test-id="delete-common-btn"]').exists('Delete common button exists');

		//on click of delete button delete modal should be visible
		await AssetsList.bulkActions.deleteEntity();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.bulk_actions.delete_success_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') })}`);
	});

	test('should redirect to default All cloud assets view then select all and row selection should be visible deleting 2 assets with partial success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.entityRow.objectAt(1).select();
		await AssetsList.bulkActions.deleteEntity();
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-danger').innerText, `${this.intl.t("fs.bulk_actions.delete_failure_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') })} ${this.intl.t("fs.bulk_actions.delete_success_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') })}`);
	});

	test('should redirect to default All cloud assets view then select all and row selection should be visible deleting 3 assets with failed response', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.entityRow.objectAt(1).select();
		await AssetsList.entityRow.objectAt(2).select();
		await AssetsList.bulkActions.deleteEntity();
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-danger').innerText, `${this.intl.t("fs.bulk_actions.delete_failure_message", { count: 3, module: this.intl.t('fs.modules.cloud_assets')})}`);
	});


	test('should redirect to default All cloud assets view then restoring 1 assets with success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.bulkActions.restoreBtn();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.bulk_actions.restore_success_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') })}`);
	});

	test('should redirect to default All cloud assets view then restoring 3 assets with partial success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.entityRow.objectAt(1).select();
		await AssetsList.entityRow.objectAt(2).select();
		await AssetsList.bulkActions.restoreBtn();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-danger').innerText, `${this.intl.t("fs.bulk_actions.restore_failure_message", { count: 2, module: this.intl.t('fs.modules.cloud_assets') } )} ${this.intl.t("fs.bulk_actions.restore_success_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') } )}`);
	});

	test('should redirect to default All cloud assets view then deleting 1 assets permanently with success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.bulkActions.deleteForeverBtn();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.bulk_actions.delete_forever_success_message", { count: 1, module: this.intl.t('fs.modules.cloud_asset') })}`);
	});

	test('should redirect to default All cloud assets view then deleting 2 assets permanently with success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		await AssetsList.entityRow.objectAt(0).select();
		await AssetsList.entityRow.objectAt(1).select();
		await AssetsList.bulkActions.deleteForeverBtn();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.bulk_actions.delete_forever_success_message", { count: 2, module: this.intl.t('fs.modules.cloud_assets') })}`);
	});

	test('should redirect to default All cloud assets view then clicking empty trash should clear all the assets permanently with success', async function (assert) {
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE)
		await AssetsList.visitCloudListPage();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		await AssetsList.bulkActions.emptyTrash();

		assert.ok(AssetsList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await AssetsList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.bulk_actions.clear_trash_success_msg")}`);
	});

	test('should display filter and search based on selected view', async function(assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 1;
			},
		}
		await AssetsList.visitCloudListPage();

		const router = this.owner.lookup('service:router');
		let viewName;

		await AssetsList.clickFilterToggleButton();

		// --- All view - (filter and search) ---

		// 1 Assert if the filter and search is visible in All View.
		viewName = router.currentRoute.params.view;
		assert.equal(viewName, 'all', 'Default All View');
		assert.ok(AssetsList.isFilterVisible, 'Filter is visible');
		assert.ok(AssetsList.isSearchVisible, 'Search is visible');

		// 2. Assert if query params and set correctly in the url

		// 2.1 Select department, locations and impact in filter and apply
		await applyFilterValues();
		await FormFields.autocompleteSelectMultipleByText('lf_lookup_of_locations_for_service_1', 'ind', 'India');
		await AssetsList.clickApplyFilter();

		const responseString = jsonStringify([
			{
				"value": "0",
				"condition": "created_at",
				"type": "custom_field",
				"operator": "is_greater_than"
			},
			{
				"value": "4",
				"condition": "asset_type",
				"operator": "is",
				"type": "default"
			},
			{
				"value": [
					"1"
				],
				"condition": "impact",
				"operator": "is_in",
				"type": "default"
			},
			{
				"value": [
					"1"
				],
				"condition": "location",
				"operator": "is_in",
				"type": "default"
			},
			{
				"value": [
					"-1"
				],
				"condition": "department_id",
				"type": "custom_field",
				"operator": "is_in"
			},
			{
				"value": [
					{
						"id": "2",
						"value": "Test Team",
						"name": "Test Team",
						"details": "Test Team <test@freshservice.com>",
						"email": "test@freshservice.com"
					}
				],
				"condition": "requester",
				"operator": "is_in",
				"type": "default"
			},
			{
				"value": "12",
				"condition": "workspace_id",
				"operator": "is",
				"type": "default"
			},
			{
				"value": [
					{
						"id": 11,
						"value": "India",
						"name": "India"
					}
				],
				"condition": "lf_lookup_of_locations_for_service_1",
				"type": "custom_field",
				"operator": "is_in"
			},
			{
				"value": "2",
				"condition": "cost_246",
				"type": "custom_field",
				"operator": "is"
			},
			{
				"value": "is_greater_than",
				"condition": "cost_246_operator",
				"type": "custom_field",
				"operator": "is"
			}
		]);
		assert.equal(getQueryParam(router, 'query_hash'), responseString, 'Applied filter should match with queryParams');

		// 2.2 Navigate to next page
		await AssetsList.clickNextPage();
		assert.equal(getQueryParam(router, 'page'), '2', 'Current Page is 2');

		// 2.3 Apply Sort and again on the same column, should toggle order type.
		await AssetsList.table.columns[1].sort();
		assert.equal(getQueryParam(router, 'order_by'), 'ci_type_name', 'Current Sorted column is asset type');
		assert.equal(getQueryParam(router, 'order_type'), 'desc', 'Current Order by is desc');
		await AssetsList.table.columns[1].sort();
		assert.equal(getQueryParam(router, 'order_type'), 'asc', 'Current Order type is asc');

		// 2.4 Apply Search
		await AssetsList.searchForAsset('asset 1');
		assert.equal(AssetsList.searchValue, 'asset 1', 'Search term should match');

		// --- Last 30 days View - (filter) ---

		// 3 Validate if Query Params are reset
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickLast30Days();
		assert.equal(getQueryParam(router, 'page'), '1', 'Current page is 1');
		assert.equal(getQueryParam(router, 'order_by'), 'name', 'Current Sorted column is display name');
		assert.equal(getQueryParam(router, 'order_type'), 'desc', 'Current Order type is desc');
		assert.notOk(getQueryParam(router, 'query_hash'), 'Query hash is null');

		// 3.1 Assert if filter is visible and search is hidden
		viewName = router.currentRoute.params.view;
		assert.equal(viewName, 'last_30_days', 'Last 30 days View');
		assert.ok(AssetsList.isFilterVisible, 'Filter is visible');
		assert.notOk(AssetsList.isSearchVisible, 'Search should not be visible');
		// Assert query Params

		// --- Tash View - (filter) ---
		// 4 Asset if filter is not visible and search is visible.
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickDeleted();
		assert.equal(AssetsList.searchValue, '', 'Search term should be resetted');
		viewName = router.currentRoute.params.view;
		assert.equal(viewName, 'deleted', 'Deleted View');
		assert.notOk(AssetsList.isFilterVisible, 'Filter is not visible');
		assert.ok(AssetsList.isSearchVisible, 'Search is visible');
	});

	test('should display/hide filter sidepane when search and filter is applied', async function(assert) {
		await AssetsList.visitCloudListPage();
		await AssetsList.clickFilterToggleButton(); // trigger filter sidepane
		assert.ok(AssetsList.isSearchVisible, 'Search is visible');
		assert.ok(AssetsList.isFilterVisible, 'Filter is visible');
		await AssetsList.searchForAsset('asset 1');
		await AssetsList.triggerAssetSearch({code: 'Enter', which: 13});
		// Filter should be visible, since filter is not applied
		assert.ok(AssetsList.isFilterVisible, 'Filter is visible after search, since no filters are applied');

		// When filter is applied, search should be cleared
		await applyFilterValues();
		await AssetsList.clickApplyFilter();
		assert.equal(AssetsList.searchValue, '', 'Search is cleared on applying filter');

		// When search is applied,
		await AssetsList.searchForAsset('asset 2');
		await AssetsList.triggerAssetSearch({code: 'Enter', which: 13});
		assert.notOk(AssetsList.isFilterVisible, 'Filter should not be visible');
		await AssetsList.clickClearSearch();
		assert.ok(AssetsList.isFilterVisible, 'Filter should be visible');
	});

	test('should be able to retain queryparams on reload/ reset queryparams when reset filter is done', async function(assert) {
		// Enabling department feature flag
		stubCurrentAccount(TEST_ACCOUNT_WITH_DEPT_SEARCH);
		const router = this.owner.lookup('service:router');

		await AssetsList.visitCloudListPage();
		await AssetsList.clickFilterToggleButton();

		await applyFilterValues();
		await FormFields.autocompleteSelectMultiple('department_id', 'Support');
		await AssetsList.clickApplyFilter();

		// Reload Page
		assert.ok(getQueryParam(router, 'query_hash'), filterQueryHash, 'Query hash is updated in url');
		await AssetsList.visitDashboardPage();
		await AssetsList.visitCloudListPage();
		assert.ok(getQueryParam(router, 'query_hash'), filterQueryHash, 'Query hash is retained in url after page reload');

		// click reset Filter
		assert.ok(AssetsList.isResetFilterButtonVisible, 'Reset filter button should be visible');
		await AssetsList.clickResetFilter();
		assert.notOk(getQueryParam(router, 'query_hash'), 'Query hash is resetted');

		// page: query params should be reset on search
		await AssetsList.searchForAsset('asset 1');
		await AssetsList.triggerAssetSearch({code: 'Enter', which: 13});
		// navigate to second page
		await AssetsList.clickNextPage();
		await AssetsList.clickClearSearch();
		assert.equal(getQueryParam(router, 'page'), '1', 'Page is resetted to 1, when search is applied');
	});

	test('should be able to perform add/remove column operations on table and navigations with query params intact', async function(assert) {
		const router = this.owner.lookup('service:router');

		// Update table column customization
		await AssetsList.visitCloudListPage();
		await AssetsList.columnCustomizer.open();
		assert.equal(AssetsList.columnCustomizer.orderedColumnsCount, 2, 'Table has 2 selected columns');
		await AssetsList.columnCustomizer.selectedColumns[1].toggleCheckbox();
		assert.equal(AssetsList.columnCustomizer.orderedColumnsCount, 3, 'Table has 3 selected columns');
		await AssetsList.columnCustomizer.update();
		// assert the added column now
		assert.equal(AssetsList.table.columnsCount, 3, 'Table has 3 columns');

		// assert if removed from query param as well - router queryparam
		await AssetsList.visitDashboardPage();
		await AssetsList.visitCloudListPage({ order_by: 'some_random_col_name', order_type: 'asfas' });
		assert.equal(getQueryParam(router, 'order_by'), 'name', 'Order by - Query Param is resetted if invalid param is provided');
		assert.equal(getQueryParam(router, 'order_type'), 'desc', 'Order type - Query Param is resetted if invalid param is provided')
	});

	test('should display empty states correctly as per filter/search/view applied', async function(assert) {
		window.WorkspaceStrategiesUtils = {
			getsearchVisiblityStrategy: function () {
				return 1;
			},
		}
		const router = this.owner.lookup('service:router');

		await AssetsList.visitCloudListPage();
		await AssetsList.clickFilterToggleButton();

		// On navigating to different View has no data
		this.server.schema.assets.all().destroy();
		await AssetsList.viewList.open();
		await AssetsList.viewList.default.clickLast30Days();
		assert.equal(router.currentRoute.params.view, 'last_30_days', 'Last 30 days View');
		assert.ok(AssetsList.emptyState.isEmptyStateVisible, 'Empty state is visible for last 30 days.');
		this.server.createList('asset', 35);
		await AssetsList.emptyState.navigateToDefaultView();
		assert.equal(router.currentRoute.params.view, 'all', 'All View');

		// Apply Filter and no matching results
		await applyFilterValues();
		this.server.schema.assets.all().destroy();
		await AssetsList.clickApplyFilter();
		assert.equal(getQueryParam(router, 'query_hash'), filterQueryHash, 'Filter is applied');
		assert.ok(AssetsList.emptyState.isEmptyStateVisible, 'Empty state is visible if filter results are empty.');
		this.server.createList('asset', 35); // load data again
		await AssetsList.emptyState.resetFilter();
		assert.notOk(getQueryParam(router, 'query_hash'), 'Filter is resetted');

	});

	test('should be able to navigate between rows using keyboard shortcuts', async function(assert) {
		// Do keyboard shortcuts navigations
		// assert if the highlight is working properly
		// assert if navigation is working propertly to legacy page
		const router = this.owner.lookup('service:router');
		const openUrlInPjaxStub = sinon.stub(commonUtils, 'openUrlInPjax').returns('navigating to legacy page');

		await AssetsList.visitCloudListPage();
		await AssetsList.table.focusTable();
		assert.ok(AssetsList.table.rows[0].isHighlightMarkerVisible, 'Highlight Marker visible in row 1');
		await AssetsList.table.nextRow();
		assert.ok(AssetsList.table.rows[1].isHighlightMarkerVisible, 'Highlight Marker visible in row 2');
		await AssetsList.table.prevRow();
		assert.ok(AssetsList.table.rows[0].isHighlightMarkerVisible, 'Highlight Marker visible in row 1, previous row');

		await AssetsList.table.openDetailPage();
		assert.ok(openUrlInPjaxStub.calledOnce, 'Navigated to legacy page');

		// Navigate to next page
		assert.equal(getQueryParam(router, 'page'), '1', 'Current Page is 1');
		await AssetsList.table.goToNextPage();
		assert.equal(getQueryParam(router, 'page'), '2', 'Current Page is 2');
		// Navigate to next page
		await AssetsList.table.goToPrevPage();
		assert.equal(getQueryParam(router, 'page'), '1', 'Current Page is 1');
	});

	test('should restrict sort when search is applied or on asset type change', async function(assert) {
		const router = this.owner.lookup('service:router'),
			store = this.owner.lookup('service:store');

		await AssetsList.visitCloudListPage();
		await AssetsList.clickFilterToggleButton();

		await AssetsList.columnCustomizer.open();
		await AssetsList.columnCustomizer.selectedColumns[17].toggleCheckbox();
		await AssetsList.columnCustomizer.update();
		await AssetsList.table.columns[2].sort();
		assert.equal(getQueryParam(router, 'order_by'), 'type_fields.level1_11', 'Sorted column is Level1');
		await AssetsList.searchForAsset('asset 1');
		await AssetsList.triggerAssetSearch({code: 'Enter', which: 13});
		assert.equal(getQueryParam(router, 'order_by'), 'name', 'Sorted column is resetted back to name');

		// on asset type change, previously asset type sorted column should be removed
		await AssetsList.clickClearSearch();
		await AssetsList.table.columns[2].sort();
		// if sorted header is removed on column update
		await AssetsList.columnCustomizer.open();
		await AssetsList.columnCustomizer.removeLastColumn();
		// delete the sorted record, mocking this for asset type change
		await store.peekRecord('cloud-table-header', 'level1_11').unloadRecord();
		await AssetsList.columnCustomizer.update();
		assert.equal(getQueryParam(router, 'order_by'), 'name', 'Sorted column is resetted back to name');
	});

	test('should validate number fields in filter', async function(assert) {
		await AssetsList.visitCloudListPage();
		await AssetsList.clickFilterToggleButton();
		await AssetsList.fillCostField('2');
		await assert.equal(AssetsList.costFieldValue, '', 'Number field value should be blank since number operator is not set');
		await FormFields.selectSingle('cost_246_operator', '1');
		await AssetsList.fillCostField('2');
		await assert.equal(AssetsList.costFieldValue, '2', 'Number field value should be 2 since number operator is set');
		await AssetsList.clearCostFieldOperator();
		await assert.equal(AssetsList.costFieldValue, '', 'Number field value should be blank since number operator is cleared');
	});

	test('should be able to take action on a cloud resource', async function(assert) {
		this.server.loadFixtures('service-items');
		const AWS_MKP_APP = {
			id: 1, name: 'aws_cloud_discovery', installed: true, latestVersionId: 26518
		};
		window.APP_ENV = 'staging';
		this.server.post('/api/_/catalog/service-items/576/place-request', function() {
			return {
				service_request: {
					id: 30,
					priority: {
						name: "low",
						id: 1
					},
					custom_fields: {}
				}
			}
		});
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE);
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(marketplaceAdapter, 'initializeMarketplaceManager');
		sinon.stub(marketplaceAdapter, 'marketplaceManager').value({
			getCollections: sinon.stub().returns({ apps: [AWS_MKP_APP] })
		});

		// Case1: Select action type and take the appropriate action
		await AssetsList.visitCloudListPage();
		await AssetsList.table.rows[0].selectRow();

		await AssetsList.table.rows[1].selectRow();
		assert.ok(AssetsList.bulkActions.takeActionBtnDisabled, 'Take action button should be disabled');

		await AssetsList.table.rows[1].selectRow();
		assert.notOk(AssetsList.bulkActions.takeActionBtnDisabled, 'Take action button should be enabled now');

		await AssetsList.bulkActions.takeActionBtn();
		assert.ok(AssetsList.takeActionModal.isVisible, 'Take action modal is visible');
		await FormFields.selectSingle('selectedActionType', '1');
		await AssetsList.takeActionModal.submit();
		assert.ok(AssetsList.takeActionModal.isSummaryDetailVisible, 'Summary view is visible after SR submission');
		assert.equal(AssetsList.takeActionModal.srCreatedInfo, this.intl.t('fs.assets.take_action.created'), 'SR created text should be displayed');
		await AssetsList.takeActionModal.closeModal();

		// Case2: Display empty state if catalogs are not available in take action
		this.server.get('/api/_/cloud-assets/catalog-item', errorResponses[HTTP_STATUS_CODES.NotFound], +HTTP_STATUS_CODES.NotFound);
		await AssetsList.table.rows[0].selectRow();
		await AssetsList.bulkActions.takeActionBtn();
		assert.ok(AssetsList.emptyState.isEmptyStateVisible, 'Empty state is visible if no catalogs are found');
	});

	test('should handle disabled take action cases on a cloud resource when action is not supported', async function(assert) {
		this.server.loadFixtures('service-items');
		const AWS_MKP_APP = {
			id: 1, name: 'aws_cloud_discovery', installed: true, latestVersionId: 26518
		};
		window.APP_ENV = 'staging';
		this.server.post('/api/_/catalog/service-items/576/place-request', function() {
			return {
				service_request: {
					id: 30,
					priority: {
						name: "low",
						id: 1
					},
					custom_fields: {}
				}
			}
		});
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE);
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(marketplaceAdapter, 'initializeMarketplaceManager');
		sinon.stub(marketplaceAdapter, 'marketplaceManager').value({
			getCollections: sinon.stub().returns({ apps: [AWS_MKP_APP] })
		});

		// Unload existing assets and create new ones that don't support cloud actions
		this.server.schema.assets.all().destroy();
		this.server.createList('asset', 35, { is_cloud_action_supported: false });

		await AssetsList.visitCloudListPage();
		await AssetsList.table.rows[0].selectRow();

		assert.ok(AssetsList.bulkActions.takeActionBtnDisabled, 'Take action button should be disabled');
		await AssetsList.bulkActions.takeActionBtnHover();

		const tooltipElement = document.querySelector('.tippy-box');
		assert.ok(tooltipElement, 'Tooltip should be visible');
		assert.equal(tooltipElement.textContent.trim(), this.intl.t('fs.assets.take_action.not_supported'), 'Tooltip text should be displayed');
	});

	test('should handle disabled take action cases on a cloud resource when its app is not installed', async function(assert) {
		this.server.loadFixtures('service-items');
		const AWS_MKP_NOT_INSTALLED_APP = {
			id: 1, name: 'aws_cloud_discovery', installed: false, latestVersionId: 26518
		};
		window.APP_ENV = 'staging';
		this.server.post('/api/_/catalog/service-items/576/place-request', function() {
			return {
				service_request: {
					id: 30,
					priority: {
						name: "low",
						id: 1
					},
					custom_fields: {}
				}
			}
		});
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE);
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(marketplaceAdapter, 'initializeMarketplaceManager');
		sinon.stub(marketplaceAdapter, 'marketplaceManager').value({
			getCollections: sinon.stub().returns({ apps: [AWS_MKP_NOT_INSTALLED_APP] })
		});

		// Case1: Select action type and take the appropriate action
		await AssetsList.visitCloudListPage();
		await AssetsList.table.rows[0].selectRow();

		assert.ok(AssetsList.bulkActions.takeActionBtnDisabled, 'Take action button should be disabled');
		await AssetsList.bulkActions.takeActionBtnHover();

		const tooltipElement = document.querySelector('.tippy-box');
		assert.ok(tooltipElement, 'Tooltip should be visible');
		assert.equal(tooltipElement.textContent.trim(), this.intl.t('fs.assets.take_action.install_required'), 'Tooltip text should be displayed');
	});

	test('should handle disabled take action cases on a cloud resource when its app is not updated', async function(assert) {
		this.server.loadFixtures('service-items');
		const AWS_MKP_NOT_INSTALLED_APP = {
			id: 1, name: 'aws_cloud_discovery', installed: true, latestVersionId: 26517
		};
		window.APP_ENV = 'staging';
		this.server.post('/api/_/catalog/service-items/576/place-request', function() {
			return {
				service_request: {
					id: 30,
					priority: {
						name: "low",
						id: 1
					},
					custom_fields: {}
				}
			}
		});
		stubCurrentUser(TEST_USER_WITH_MANAGE_CI_PRIVILEGE);
		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		sinon.stub(marketplaceAdapter, 'initializeMarketplaceManager');
		sinon.stub(marketplaceAdapter, 'marketplaceManager').value({
			getCollections: sinon.stub().returns({ apps: [AWS_MKP_NOT_INSTALLED_APP] })
		});

		// Case1: Select action type and take the appropriate action
		await AssetsList.visitCloudListPage();
		await AssetsList.table.rows[0].selectRow();

		assert.ok(AssetsList.bulkActions.takeActionBtnDisabled, 'Take action button should be disabled');
		await AssetsList.bulkActions.takeActionBtnHover();

		const tooltipElement = document.querySelector('.tippy-box');
		assert.ok(tooltipElement, 'Tooltip should be visible');
		assert.equal(tooltipElement.textContent.trim(), this.intl.t('fs.assets.take_action.update_required'), 'Tooltip text should be displayed');
	});

	test('Check for export button with export privilege', async function(assert) {
		stubCurrentUser({
			preferences: { shortcuts_enabled: true },
			privileges: ['view_ci', 'export_ci'],
			userData: {
				privileged_workspaces: { view_ci: [8, 11, 9, 12, 23] , export_ci: [8, 11, 9, 12, 23] }
			}
		});
		stubCurrentAccount({
			temp_features: ['cloud_inventory_enhancements', 'itam_deprecated_cloud_actions', 'advanced_cloud_hierarchy_migration'],
			features: ['cmdb'],
			isMultiWorkspaceMode: true,
		});
		await AssetsList.visitCloudListPage();
		await assert.ok(AssetsList.isExportButtonVivible, 'Export filter button should  be visible');
	});

	test('Check for export button with export privilege and no multiworkspace mode', async function(assert) {
		stubCurrentUser({
			preferences: { shortcuts_enabled: true },
			privileges: ['view_ci', 'export_ci'],
			userData: {
			}
		});
		stubCurrentAccount({
			temp_features: ['cloud_inventory_enhancements', 'itam_deprecated_cloud_actions', 'advanced_cloud_hierarchy_migration'],
			features: ['cmdb'],
			isMultiWorkspaceMode: false,
		});
		await AssetsList.visitCloudListPage();
		await assert.ok(AssetsList.isExportButtonVivible, 'Export filter button should  be visible');
	});
});
