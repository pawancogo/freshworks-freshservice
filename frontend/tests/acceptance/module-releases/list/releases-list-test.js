import { module, test } from 'qunit';
import { visit, currentURL, settled, click, waitFor, waitUntil, find } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import window, { setupWindowMock } from 'ember-window-mock';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { triggerKeyDown } from 'ember-keyboard';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import ReleasesList from 'freshservice/tests/pages/components/module-releases/list';
import ColumnCustomizer from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-customizer';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import errorResponses from 'freshservice/tests/lib/error-responses';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';
import FailedItemsPage from 'freshservice/tests/pages/components/ui-components/bulk-actions/failed-items';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';

import { setCookies, deleteCookies }  from 'freshservice/tests/helpers/cookies';

const TEST_USER = {
	isAdmin: true,
	privileges: ['view_releases', 'edit_releases', 'delete_releases'],
	scopes: ['all_releases'],
	starred_release_filters: [],
	preferences: { release_ui_preference: 'table', shortcuts_enabled: true }
};

const ESM_TEST_USER = {
	...TEST_USER,
	userData: {
		privileged_workspaces: {
			view_releases: [8, 11, 9, 12, 2],
			edit_releases: [8, 11, 9, 12, 2]
		}
	}
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: [],
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
	isMultiWorkspaceMode: true,
};

const ESM_TEST_ACCOUNT_WITH_LIST_VIEW_ENHANCEMENTS = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
	isMultiWorkspaceMode: true,
};

const TEST_ACCOUNT_WITHOUT_FEATURE = {
	features: [],
	temp_features: [],
};

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

const urlSearchData = (searchString) => {
	if (!searchString) return false;

	return searchString
		.substring(1)
		.split('&')
		.reduce((result, next) => {
			let pair = next.split('=');
			result[decodeURIComponent(pair[0])] = decodeURIComponent(pair[1]);

			return result;
		}, {});
};

const getFilterData = ({ server }, filter) => server.schema.releaseFilters.find(filter)?.query_hash || [];

const assertDateFieldOptions = (options, assert, intl) => {
	assert.equal(options[0], intl.t('fs.common.date.today'));
	assert.equal(options[1], intl.t('fs.common.date.this_week'));
	assert.equal(options[2], intl.t('fs.common.date.this_month'));
	assert.equal(options[3], intl.t('fs.common.date.last_two_months'));
	assert.equal(options[4], intl.t('fs.common.date.last_six_months'));
	assert.equal(options[5], intl.t('fs.common.date.time_period'));
};

const EMPTY_STATE_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
	isSingleWsMode: true,
	subscription: {
		account_in_trail: true
	},
	NARegionSignup: true,
	hasAllReleasesData: false
}

const USER_WITH_MANAGE_PRIVILEGE = {
	isAdmin: true,
	isAgent: true,
	privileges: ['view_releases', 'edit_releases', 'delete_releases', 'manage_releases', 'create_releases'],
	scopes: ['all_changes'],
	starred_release_filters: [],
	preferences: { release_ui_preference: 'table', shortcuts_enabled: true }
}

async function performKeyboardActionForKeys(keys) {
	for(let i = 0; i < keys.length; i++) {
		await triggerKeyDown(keys[i]);
	}
	await waitFor('.toaster__message');
	await settled();
}

module('Acceptance | Release Ember List Page', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			dashboard: {
				sample_dashboard: {
					preview_msg: "This dashboard is built on sample data. Checkout <button id=\"preview_dashboard_video\" class=\"btn-link\">how it works</button> or <button id=\"dismiss_sample_db_banner\" class=\"btn-link\">dismiss</button> to view real data"
				}
			}
		}
	});

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.store = this.owner.lookup('service:store');

		this.owner.lookup('service:moment').setLocale('en');

		// Prepare data for the page
		this.server.loadFixtures('release-filters');

		clearStorages();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:currentAccount');
		clearStorages();
	});

	const prepareMockData = ({ server }) => {
		server.createList('release', 1, {status: 1, priority: 4, known_error: true});
		server.createList('release', 1, {status: 1, priority: 3});
		server.createList('release', 2, {status: 2, priority: 4});
		server.createList('release', 2, {status: 3, priority: 4});
	};

	/* 1. Redirection tests */

	// 1.1
	test('visiting release list route (a/releases/view) should redirect to dashboard if itil_modules feature is not enabled', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);
		await visit(`/releases/view`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in release list page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 1.2
	test('visiting release list route (a/releases/view) should load the route redirected to default filter if view_release privilege is present', async function (assert) {
		await visit(`/releases/view`);

		assert.equal(currentURL(), `/releases/view/my_open`, 'Release list page rendered successfully');
	});

	// 1.3
	test('visiting release list route (a/releases/view) should redirect to dashboard if view_release privilege is not present', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		await visit(`/releases/view`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in release list page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	/* 2. Basic render tests */

	// 2.1
	test(`Land via url and check 'all' filter url, data, filter fields`, async function (assert) {
		let filter = 'all';
		let filterDataHash = getFilterData(this, filter);

		const assertionsInForEachCallback = filterDataHash.length;
		const assertionsAtTopLevel = 2;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		prepareMockData(this);
		window.location.href = '/a/releases/all';
		let EXPECTED_OBJ = {
			'all': {
				value: {
					'created_at': this.intl.t('fs.common.date.last_six_months')
				},
				count: 6
			},
		}
		const { value: expectedValue, count: expectedCount } = EXPECTED_OBJ[filter];

		await ReleasesList.visitPageWithFilter({ view_id: filter });

		assert.equal(currentURL(), ReleasesList.urls.all, `>>> Url is '${ReleasesList.urls.all}' as expected`);
		assert.equal(TcprList.table.numTableRows, expectedCount, `${expectedCount} matching results in the table as expected`);

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TcprList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 2.2
	test('Apply filter operation - basic checks', async function (assert) {
		prepareMockData(this);
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });

		assert.equal(TcprList.table.numTableRows, 6, `6 matching results in the table as expected for all filters`);

		// 1. Apply filter operation
		await FormFields.selectSingle('status', 0); // Status = 'Open'
		await TcprList.clickPriorityCBUrgentChoice();
		await TcprList.clickApplyFilterBtn(); // Apply filter

		// 1.1 Query params check
		const { order_by: orderBy, order_type: orderType, query_hash } = urlSearchData(currentURL().replace(ReleasesList.urls.all, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(orderBy, 'created_at', `After apply filter, filter param 'order_by' is 'created_at' as expected `);
		assert.equal(orderType, 'desc', `Filter param 'order_type' is 'desc' as expected`);

		let expected = { status: ['1'], priority: ['4'], created_at: 'six_months' };

		const assertionsInForEachCallback = queryHash.length;
		const assertionsAtTopLevel = 4;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});

		assert.equal(TcprList.table.numTableRows, 1, `1 matching results displayed after applying filter`);
	});

	//2.3
	test("Should be able to choose 'IT' workspace and apply filters", async function (assert) {
		this.server.createList('release', 5, { status: 2, priority: 2 });
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await FormFields.selectSingle('workspace_id', '0'); //Choose first option in dropdown list
		await TcprList.clickApplyFilterBtn(); // Apply filter

		assert.equal(FormFields.getPSDropdownSelectedTextByName('workspace_id'), 'IT\nIT', 'Workspace option is selected');

		const { query_hash } = urlSearchData(currentURL().replace(ReleasesList.urls.all, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(queryHash[0].value, '2', 'Query param value for workspace is 2 as expected');
	});

	//2.4
	test('Clicking on the subject link will redirect to details page', async function (assert) {
		this.server.get('/api/_/releases/:id', { //Added as hack, navigating to details page by clicking on the subject link throws an error
			'releases': {},
		});

		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await click('[data-test-id="subject-card-wrapper"]');

		assert.ok(ReleasesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 2.5 Empty states when search service is disabled
	test('Should show new empty states for release when conditions are met', async function (assert) {
		/**
			* Conditions for loading Empty State
			* User belongs to NA region
			* User has manage access for the module
			* No data is present for the module
			* Trial account
			* Single Workspace mode
		*/
		this.emptyStateService = this.owner.lookup('service:empty-state');
		stubCurrentAccount(EMPTY_STATE_ACCOUNT);
		stubCurrentUser(USER_WITH_MANAGE_PRIVILEGE);
		this.server.get('/api/_/releases', {
			'releases': [],
			'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
		}); // empty response

		const mockResponseLoadSampleDataSuccess = {
			failed_modules: [],
			success_modules: ['release']
		}
		this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		await ReleasesList.visitPageWithAllFilterAndDefaultQuery1();
		assert.ok(EmptyState.emptyStateVisible);
		assert.ok(EmptyState.emptyStateIllustrationVisible);
		assert.equal(EmptyState.emptyStateHeaderText, this.intl.t('fs.releases.empty_state.title'));
		assert.equal(EmptyState.emptyStateDescText, this.intl.t('fs.releases.empty_state.desc'));
		await EmptyState.clickLoadSampleData();
		assert.notOk(EmptyState.emptyStateVisible);
		assert.ok(TcprList.table.emptyStateExists, 'release page is loaded');
	});

	// 2.6 Empty states when search service is enabled
	test('Should show new empty states when conditions are met - With search service', async function (assert) {
		stubCurrentAccount({
			...EMPTY_STATE_ACCOUNT,
			temp_features: ['workload_management']
		});
		stubCurrentUser(USER_WITH_MANAGE_PRIVILEGE);

		let retryCount = 0;

		this.server.get('/api/_/releases', () => {
			retryCount++;
			return {
				'releases': [],
				'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
			}
		}); // empty response

		const mockResponseLoadSampleDataSuccess = {
			failed_modules: [],
			success_modules: ['release']
		}
		this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		await ReleasesList.visitPage();

		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');

		retryCount = 0;
		await EmptyState.clickLoadSampleData();

		await waitUntil(() => ReleasesList.emptyStateExists, { timeout: 8000 });

		assert.equal(retryCount, 5, 'Retry fetch called 1 + 4 times');
		assert.ok(ReleasesList.emptyStateExists, 'Retry fetch called 4 times and then loaded empty state');
	});

	/* 3. Invalid filter cases */

	// 3.1
	test('Access an invalid view (404) via url and should auto-redirect to default view, along with failure toastr', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;
		this.server.get('/api/_/release-filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await ReleasesList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), ReleasesList.urls.myOpen, 'Auto-redirected to the default filter when landing in an invalid view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 3.2
	test('Access a forbidden view (403) via url and should auto-redirect to default view, along with failure toastr', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.Forbidden;
		this.server.get('/api/_/release-filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await ReleasesList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), ReleasesList.urls.myOpen, 'Auto-redirected to the default filter when landing in a forbidden view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	/* 4. Hidden filter cases */

	// 4.1
	test(`Check hidden filter ('unassigned + default_query=0')`, async function (assert) {
		await ReleasesList.visitPageWithUnassignedFilterAndDefaultQuery0();
		let EXPECTED_OBJ = {
			'unassigned': {
				value: { 'created_at': this.intl.t('fs.common.date.last_six_months'), 'agent_id': [this.intl.t('fs.common.unassigned')] },
			}
		}

		const filter = 'unassigned';
		const { value: expectedValue } = EXPECTED_OBJ[filter];
		const filterDataHash = getFilterData(this, filter);

		const assertionsInForEachCallback = filterDataHash.length;
		const assertionsAtTopLevel = 0;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TcprList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 4.2
	test(`Check hidden filter ('all + default_query=1')`, async function (assert) {
		await ReleasesList.visitPageWithAllFilterAndDefaultQuery1();

		let EXPECTED_OBJ = {
			'all': {
				value: { 'priority': '4', 'created_at': this.intl.t('fs.common.date.last_six_months') },
			}
		}

		const filter = 'all';
		const { value: expectedValue } = EXPECTED_OBJ[filter];
		const filterDataHash = getFilterData(this, filter);
		filterDataHash.push({ 'value': ['4'], 'condition': 'priority', 'operator': 'is_in', 'type': 'default' });

		const assertionsInForEachCallback = filterDataHash.length;
		const assertionsAtTopLevel = 0;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TcprList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});


	/* 5. Auto navigation cases  */

	// 5.1
	test(`Should auto-navigate to the saved view from session storage, when trying to load '/a/releases'`, async function (assert) {
		const allViewData = { "releasesListSelectedView": JSON.stringify({ view: "all" }) };
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allViewData));

		await ReleasesList.visitPage();

		assert.equal(currentURL(), '/releases/view/all', 'Current url is spam as expected, from SS');
	});

	// 5.2
	test(`Should auto-navigate to the saved view with query params from session storage, when trying to load '/a/releases'`, async function (assert) {
		const allReleasesViewData = {
			'releasesListSelectedView': JSON.stringify({ view: "all" }),
			'releasesListPageParams::1::1': JSON.stringify({ page: 1 }),
			'releasesListQueryHash': JSON.stringify([{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }])
		};
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allReleasesViewData));

		await ReleasesList.visitPage();

		assert.ok(currentURL().startsWith('/releases/view/all'), 'Current url is all_releases as expected'); // all_releases with params
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TcprList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TcprList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});

	// 5.3
	test(`Should auto-navigate to the saved view from local storage, when trying to load '/a/releases'`, async function (assert) {
		window.localStorage.setItem('releasesListSelectedView', JSON.stringify({ view: "all" }));

		await ReleasesList.visitPage();

		assert.equal(currentURL(), '/releases/view/all', 'Current url is spam as expected, from LS');
	});

	// 5.4
	test(`Should auto-navigate to the saved view with query params from local storage, when trying to load '/a/releases'`, async function (assert) {
		const allReleasesViewData = { view: 'all' };
		window.localStorage.setItem('releasesListSelectedView', JSON.stringify(allReleasesViewData));
		const allReleasesHashData = [{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }];
		window.localStorage.setItem('releasesListQueryHash', JSON.stringify(allReleasesHashData));

		await ReleasesList.visitPage();

		assert.ok(currentURL().startsWith('/releases/view/all'), 'Current url is all_releases as expected');
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TcprList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TcprList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});


	/* 6. Preferences, banners, data checks */

	// 6.1
	test(`Should show view query form based on user preference`, async function (assert) {
		window.localStorage.setItem('releasesListViewQueryFormExpanded::1::1', false);

		await ReleasesList.visitPage();
		assert.notOk(TcprList.filterPaneExists, 'filter pane not exists');

		await TcprList.clickFilterToggle();
		assert.ok(TcprList.filterPaneExists, 'Filter pane shown to the user');
		assert.equal(window.localStorage.getItem('releasesListViewQueryFormExpanded::1::1'), 'true', 'preference key is updated in localStorage');
	});

	// 6.2
	test(`Should show trash banner in trash view`, async function (assert) {
		this.server.createList('release', 1, {status: 1, priority: 4, urgency: 3 }, 'asDeleted');

		await ReleasesList.visitPageWithFilter({ view_id: 'deleted' });

		assert.notOk(TcprList.filterToggleExists, 'filter toggle not exists');
		assert.notOk(TcprList.filterPaneExists, 'filter pane not exists');

		assert.ok(TcprList.trashBanner, 'Trash banner only visible in trash view');

		assert.equal(TcprList.table.numTableRows, 1, `1 matching result in the table as expected for Trash filter`);

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		assert.notOk(TcprList.trashBanner, 'Trash banner not visible in any other view');
	});

	// 6.3
	test(`Should be able to change view by clicking one of the views in the view list and loading data accordingly`, async function (assert) {
		prepareMockData(this);
		await ReleasesList.visitPageWithFilter({ view_id: 'my_open' });
		assert.ok(currentURL().startsWith('/releases/view/my_open'), 'Current url is new & my open view');

		assert.equal(TcprList.table.numTableRows, 2, `2 matching results in the table as expected for open filter`);

		await TcprList.burgerMenuTrigger();

		await TcprList.allViewLink();

		assert.equal(TcprList.table.numTableRows, 6, `6 matching results in the table as expected for all filter`);

		assert.ok(currentURL().startsWith('/releases/view/all'), 'Current url is all view as expected');
	});

	// 6.4
	test(`Should check custom date choices are rendering properly in release module to maintain legacy parity`, async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });

		const customDateField = await FormFields.getDataForField('cf_custom_date', true);
		const plannedStartField = await FormFields.getDataForField('planned_start_date', true);
		const plannedEndField = await FormFields.getDataForField('planned_end_date', true);

		const assertionsInForEachCallback = 3 * 6; // each date fields has 6 assertions
		const assertionsAtTopLevel = 3;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		assert.equal(customDateField.count, 6, '6 choices are shown for custom date field');
		assert.equal(plannedStartField.count, 6, '6 choices are shown for planned start date field');
		assert.equal(plannedEndField.count, 6, '6 choices are shown for planned end date field');

		assertDateFieldOptions(customDateField.options, assert, this.intl);
		assertDateFieldOptions(plannedStartField.options, assert, this.intl);
		assertDateFieldOptions(plannedEndField.options, assert, this.intl);
	});

	/* 7. Sort, navigation actions */

	// 7.1
	test('Should perform sort actions', async function (assert) {
		// 4 releases
		for(let i = 1; i < 5; i++) {
			this.server.createList('release', 1, { status: 2, priority: i });
		}

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });

		let finalFirstRow;
		let initialFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', 'Priority');
		finalFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', this.intl.t('fs.common.dir_asc'));

		assert.notEqual(initialFirstRow, finalFirstRow);
	});

	// 7.2
	test('Should navigate to next page on pressing ArrowRight', async function (assert) {
		this.server.createList('release', 31, { status: 2, priority: 2 });
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await triggerKeyDown('Alt+ArrowRight');
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	// 7.3
	test('Should navigate to next page when selecting page no', async function (assert) {
		this.server.createList('release', 31, { status: 2, priority: 2 });
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.table.paginationButtons.objectAt(1).select();
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	//7.4 unsaved filter from legacy
	test('we have to show unsaved filter from legacy if user has any on first time we migrating', async function (assert) {
		this.server.get('/api/_/release-filters/:id', () => {
			return {
				release_filter: {
					id: "my_open",
					name: "New & My Open releases",
					default: true,
					query_hash: [
						{ "condition": "status", "operator": "is_in", "value": [1], "type": "default" },
						{ "condition": "agent_id", "operator": "is_in", "value": ["-1", "0"], "type": "default" },
						{ "condition": "created_at", "operator": "is_greater_than", "value": "six_months", "type": "default" }
					],
					order_by: "created_at",
					order_type: "desc"
				},
				meta: {
					unsaved_filter: {
						filter_name: "my_open",
						order_by: "created_at",
						order_type: "desc",
						page: "1",
						total_entries: null,
						workspace_id: "1",
						query_hash: [
							{ "condition": "agent_id", "operator": "is_in", "value": ["0", "-1"], "type": "default" },
							{ "condition": "created_at", "operator": "is_greater_than", "value": "six_months", "type": "default" },
							{ "condition": "status", "operator": "is_in", "value": [ "1", "2"], "type": "default" },
							{ "condition": "priority", "operator": "is_in", "value": [ "1", "2" ], "type": "default" }
						],
						"meta": {}
					}
				}
			}
		});

		setCookies('releases_filter_name', 'my_open')

		await ReleasesList.visitPage();

		const { query_hash } = urlSearchData(currentURL().replace(ReleasesList.urls.myOpen, ''));
		const queryHash = JSON.parse(query_hash);

		let expected = { status: ['1', '2'], priority: ['1', '2'], agent_id: ['0', '-1'], created_at: 'six_months' };

		const assertionsInForEachCallback = queryHash.length;
		const assertionsAtTopLevel = 7;
		assert.expect(assertionsAtTopLevel + assertionsInForEachCallback);

		// TODO: Add assert message in all assert statements

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});

		const statusField = TcprList.filterFieldsValue['status'];
		assert.equal(statusField[0], 'Open', 'Status field value should be equal to "Open".');
		assert.equal(statusField[1], 'On Hold', 'Status field value should be equal to "On Hold".');

		assert.ok(FormFields.isCheckBoxChecked('priority', 'Low'), 'Priority checkbox should be checked for "Low".');
		assert.ok(FormFields.isCheckBoxChecked('priority', 'Medium'), 'Priority checkbox should be checked for "Medium".');

		const agentField = TcprList.filterFieldsValue['agent_id'];
		assert.equal(agentField[0], this.intl.t('fs.common.me'), 'First agent field value should be equal to "fs.common.me".');
		assert.equal(agentField[1], this.intl.t('fs.common.unassigned'), 'Second agent field value should be equal to "fs.common.unassigned".');
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_six_months'), 'Created at field should be equal to "six months".');

		deleteCookies('releases_filter_name');
	});

	test('we have to redirect to default filter when api returns no unsaved filter param on first time we migrating', async function (assert) {
		this.server.get('/api/_/release-filters/:id', () => {
			return {
				release_filter: {
					id: "my_open",
					name: "New & My Open releases",
					default: true,
					query_hash: [
						{ "condition": "status", "operator": "is_in", "value": [1], "type": "default" },
						{ "condition": "agent_id", "operator": "is_in", "value": ["-1", "0"], "type": "default" },
						{ "condition": "created_at", "operator": "is_greater_than", "value": "six_months", "type": "default" }
					],
					order_by: "created_at",
					order_type: "desc"
				},
				meta: {
				}
			}
		});

		setCookies('releases_filter_name', 'my_open')
		await ReleasesList.visitPage();

		assert.equal(currentURL(), `/releases/view/my_open`, 'Redirected to default filter');
		deleteCookies('releases_filter_name');
	});

	// 7.5 Invalid Query param (Page number)
	test('Should navigate to first page when we send invalid page query param', async function (assert) {
		this.server.createList('release', 31, { status: 2, priority: 2 });
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		window.location.href = '/a/releases/all?order_by=created_at&order_type=desc&page=3';

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await settled();

		let activeTablePage = document.querySelector("[data-test-id='pagination-active']");
		assert.equal(activeTablePage.innerText, '1', 'Auto-redirected to the first page in release list page');
	});


	/* 8. Bulk actions */

	//TODO: Un skip, once bulk actions are implemented
	// 8.1
	test('Should perform bulk actions - pick up all releases', async function (assert) {
		this.server.createList('release', 10, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.selectAll();
		await TcprList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.2
	test('Should perform bulk actions - pick up 2 releases', async function (assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.3
	test('Should trigger pickup shortcut for selected rows - pick up 2 releases', async function (assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2, is_editable: true });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await triggerKeyDown('@');
		await settled();

		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.4
	test('Should trigger pickup shortcut for highlighted row - pick up highlighted release', async function (assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2, is_editable: true });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await triggerKeyDown('@');
		await settled();

		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.5
	test('Should perform bulk actions - assign 1 release', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		this.server.createList('release', 1, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.openAssignTo();
		await TcprList.bulkActions.groupsTab.objectAt(0).selectGroup();
		await TcprList.bulkActions.agentsTab.objectAt(0).selectAgent();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.6
	test('Should perform bulk actions - assign 2 releases', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		this.server.createList('release', 2, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.openAssignTo();
		await TcprList.bulkActions.groupsTab.objectAt(0).selectGroup();
		await TcprList.bulkActions.agentsTab.objectAt(0).selectAgent();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.7
	test('Should perform bulk actions - delete 1 release', async function (assert) {
		this.server.createList('release', 1, { status: 2, source: 2, priority: 2 });

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.bulkActions.deleteEntity();
		assert.ok(TcprList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await TcprList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tcpr_common.details.single_delete_success_message", { count: 1, module: this.intl.t('fs.modules.release') })}`);
	});

	// 8.8
	test('Should perform bulk actions - delete 2 releases and restored successfully', async function (assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2 });

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.deleteEntity();
		assert.ok(TcprList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await TcprList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.releases.errors.delete_success_message_plural_shortly", { count: 2 })}`);
	});

	// 8.9
	test('Should render table in workspace mode and show disabled move button', async function(assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2 });
		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		assert.ok(TcprList.bulkActions.disabledMoveEntity('release').get());
	});

	// 8.10
	test('Should be able to trigger delete shortcut for 2 selected rows', async function (assert) {
		this.server.createList('release', 2, { status: 2, source: 2, priority: 2, is_editable: true });

		let successToastrSpy = spyFlashMessage('success');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await triggerKeyDown('#');
		await settled();

		assert.ok(successToastrSpy.calledOnce, '2 Releases deleted successfully');
	});

	// 8.11
	test('Should be able to open bulk actions failure modal on bulk delete action failure toaster click', async function (assert) {

		let failureToastrSpy = spyFlashMessage('danger');

		this.server.createList('release', 2, { status: 2, source: 2, priority: 2 });

		this.server.delete('/api/_/releases/delete-multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.server.db.releases.slice(0, 2).map((release) => release.displayId)]
					}
				]
			}
		}, 200);

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.deleteEntity();
		assert.ok(TcprList.bulkActions.deleteConfirmModalExist, 'Delete confirmation popup shows up');
		await TcprList.bulkActions.submitConfirmation();
		await settled();

		assert.ok(failureToastrSpy.calledOnce, 'Unable to delete selected releases');

		await click('[class="flash-undo-action"] button'); // click on `2 PRB` hyperlink

		assert.ok(FailedItemsPage.isModalTitleVisible, 'Bulk delete action failed items page opened');
	});

	/* 9. Column customizer */

	//9.1
	test('Should able to freeze columns using column customizer', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();

		assert.equal(document.querySelectorAll('td.is-fixed-left').length, 4, 'Table contains 4 fixed columns');

		await ColumnCustomizer.openColumnCustomizer();
		await ColumnCustomizer.freezeColumn('assigned_to');
		await ColumnCustomizer.clickUpdateBtn();

		assert.equal(document.querySelectorAll('td.is-fixed-left').length, 5, 'After freezing "assign-to" column, table contains 5 fixed columns as expected');
	});

	/* 10. Error Cases */

	// 10.1
	test('Page should throw a failure toaster when releases list API returns 500', async function (assert) {
		this.server.get('/api/_/releases', (schema, request) => {
			if (request?.queryParams?.filter == 'all') {
				return { errors: [{ field: 'filter', code: 'invalid_value' }] };
			}
			return {
				releases: schema.db.releases,
				meta: {
					has_next: true
				}
			}
		});

		let dangerToastrSpy = spyFlashMessage('danger');
		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		assert.ok(dangerToastrSpy.calledOnce, 'Error toastr message is displayed as expected');
	});

	/* 11. Table Keyboard shortcuts */
	// 11.1
	test('Should show hover card with space keyboard shortcut', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await triggerKeyDown(' ');
		await settled();
		await waitFor('.subject-card-description');
		assert.ok(TableCells.subjectCard.contentExists, 'subject card is displayed as expected');
		await triggerKeyDown('ArrowDown');
		await waitUntil(() => {
			return find('.subject-card-content.ember-tooltip-show') === null;
		}, { timeout: 2000 });
		assert.notOk(TableCells.subjectCard.contentExists, 'subject card is closed as expected');
	});

	// 11.2
	test('Should perform bulk actions - delete 1 release via keyboard', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await performKeyboardActionForKeys(['x', '#']);
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tcpr_common.details.single_delete_success_message", { count: 1, module: this.intl.t('fs.modules.release') })}`, '1 Release has been deleted successfully');
	});

	// 11.3
	test('Should navigate to prev page with left-arrow keyboard shortcut', async function (assert) {
		this.server.createList('release', 61, { status: 2, priority: 2 });
		window.location.href = '/a/releases/all?order_by=created_at&order_type=desc&page=2';

		await ReleasesList.visitPageWithFilter({ view_id: 'all' });
		await triggerKeyDown('Alt+ArrowLeft');
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 31, 'Navigated to previous page successfully');
	});

	// 11.4
	test('Should navigate to details page & open add note modal with "n" keyboard shortcut', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await triggerKeyDown('n');
		assert.ok(ReleasesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.5
	test('Should navigate to details page & open add task modal with "t" keyboard shortcut', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await triggerKeyDown('t');
		assert.ok(ReleasesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.6
	test('Should navigate to details page with enter keyboard shortcut', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await triggerKeyDown('Enter');
		assert.ok(ReleasesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.7
	test('Should not navigate to details page when we enter keyboard shortcut (g + t)', async function (assert) {
		this.server.createList('release', 1, { status: 1, source: 2, priority: 2 });
		await ReleasesList.visitPage();
		await triggerKeyDown('g');
		await triggerKeyDown('t');
		assert.notOk(ReleasesList.navigatedToDetailsPage);
	});

	/* 12. Empty status  */
	test('Empty state check for when no releaseis returned - clicking on link will redirect to all view page', async function (assert) {
		this.server.get('/api/_/releases', {
			'releases': [],
			'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
		}); // empty state response

		await ReleasesList.visitPageWithFilter({ view_id: 'my_open' });
		assert.ok(TcprList.table.emptyStateExists, `Empty state appears as expected`);
		await click(document.querySelector('[data-test-id="list-empty-state-link-all"]'))
		assert.equal(currentURL(), '/releases/view/all', 'Redirected to all view');
	});

	test('Should show banner when there are 10K plus releases and in last page', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT_WITH_LIST_VIEW_ENHANCEMENTS);
		stubCurrentUser(ESM_TEST_USER);
		this.server.get('/api/_/releases', (schema) => {
			return {
				'releases': schema.db.releases,
				'meta': { 'offset': 0, 'has_next': false, 'count': 10001 }
			}
		});

		this.server.createList('release', 29);
		await ReleasesList.visitPageWithFilter({ view_id: 'my_open' });

		assert.dom('.page-info-icon').exists('Page info icon is present');
		assert.dom('.alert-content').doesNotExist('Banner will present only in last page');

		const lastPage = 11;
		await TcprList.table.paginationButtons.objectAt(lastPage).select();
		await settled();

		assert.dom('.alert-content').hasText(this.intl.t('fs.errors.release_page_limit_exceeded'), 'Banner should be displayed when in last page and has more than 10k releases');
	});

	test('Should show page limit exceeded flash message when releases api failed with error code page_limit_exceeded and should redirect to last page when page is not first page', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT_WITH_LIST_VIEW_ENHANCEMENTS);
		stubCurrentUser(ESM_TEST_USER);

		this.server.createList('release', 29, { status: 2, priority: 2 });

		this.server.get('/api/_/releases', (schema, request) => {
			if (request?.queryParams?.page === '2') {
				return new Response(400, {}, { errors: [{ field: 'search_service', code: 'page_limit_exceeded' }] });
			}

			return {
				releases: schema.db.releases,
				meta: { 'offset': 0, 'has_next': false, "count": 29 }
			}
		});

		const allReleasesViewData = {
			'releasesListSelectedView': JSON.stringify({ view: 'all' }),
			'releasesListPageParams::1::1': JSON.stringify({ page: 2 })
		};
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allReleasesViewData));

		let failureToastrSpy = spyFlashMessage('danger');

		await ReleasesList.visitPage();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.release_page_limit_exceeded')), 'Page Limit Exceeded flash message is shown');


		const { page } = urlSearchData(currentURL().replace(ReleasesList.urls.all, ''));
		const perPage = 30;
		const lastPage = Math.ceil(10000 / perPage);

		assert.equal(page, lastPage, 'Redirected to last page');
	});
});
