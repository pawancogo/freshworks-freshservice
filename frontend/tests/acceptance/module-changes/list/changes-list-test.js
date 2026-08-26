import { module, test, skip } from 'qunit';
import { visit, currentURL, settled, click, waitFor, waitUntil, find } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import window, { setupWindowMock } from 'ember-window-mock';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { triggerKeyDown } from 'ember-keyboard';
import Response from "ember-cli-mirage/response";
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';
import { camelize } from '@ember/string';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import errorResponses from 'freshservice/tests/lib/error-responses';
import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import ChangesList from 'freshservice/tests/pages/components/module-changes/list';
import ColumnCustomizer from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-customizer';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';
import FailedItemsPage from 'freshservice/tests/pages/components/ui-components/bulk-actions/failed-items';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';

import { setCookies, deleteCookies }  from 'freshservice/tests/helpers/cookies';

const TEST_USER = {
	isAdmin: true,
	isAgent: true,
	privileges: ['view_changes', 'edit_changes', 'delete_changes', 'move_changes'],
	scopes: ['all_changes'],
	starred_change_filters: [],
	preferences: { change_ui_preference: 'table', shortcuts_enabled: true }
};

const ESM_TEST_USER = {
	...TEST_USER,
	userData: {
		privileged_workspaces: {
			view_changes: [1, 8, 11, 9, 12, 2],
			edit_changes: [1, 8, 11, 9, 12, 2]
		}
	}
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: [],
};

const TEST_ACCOUNT = {
	features: ['itil_modules', 'workload_management'],
	temp_features: [],
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules', 'workload_management'],
	temp_features: ['workload_management'],
	isMultiWorkspaceMode: true,
};

const TEST_ACCOUNT_WITHOUT_FEATURE = {
	features: [],
	temp_features: [],
};

const EMPTY_STATE_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
	isSingleWsMode: true,
	subscription: {
		account_in_trail: true
	},
	NARegionSignup: true,
	hasAllChangesData: false
}

const USER_WITH_MANAGE_PRIVILEGE = {
	isAdmin: true,
	isAgent: true,
	privileges: ['view_changes', 'edit_changes', 'delete_changes', 'manage_changes', 'create_changes'],
	scopes: ['all_changes'],
	starred_change_filters: [],
	preferences: { change_ui_preference: 'table', shortcuts_enabled: true }
}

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

const getFilterData = ({ server }, filter) => server.schema.changeFilters.find(filter)?.query_hash || [];

const assertDateFieldOptions = (options, assert, intl) => {
	assert.equal(options[0], intl.t('fs.common.date.today'));
	assert.equal(options[1], intl.t('fs.common.date.this_week'));
	assert.equal(options[2], intl.t('fs.common.date.this_month'));
	assert.equal(options[3], intl.t('fs.common.date.last_two_months'));
	assert.equal(options[4], intl.t('fs.common.date.last_six_months'));
	assert.equal(options[5], intl.t('fs.common.date.time_period'));
};

async function performKeyboardActionForKeys(keys) {
	for(let i = 0; i < keys.length; i++) {
		await triggerKeyDown(keys[i]);
	}
	await waitFor('.toaster__message');
	await settled();
}

/*
	Note: Few common scenarios are not written in here as those are already covered inside problems list acceptance tests
*/
module('Acceptance | Change Ember List Page', function (hooks) {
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
		this.server.loadFixtures('change-filters');

		let ws = this.server.create('workspace');
		this.store.pushPayload({ workspace: [ws] });

		clearStorages();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:currentAccount');
		clearStorages();
	});

	const prepareMockData = ({ server }) => {
		server.createList('change', 1, {status: 1, priority: 4, impact: 3 });
		server.createList('change', 1, {status: 1, priority: 3, impact: 3 });
		server.createList('change', 2, {status: 2, priority: 4, impact: 2 });
		server.createList('change', 2, {status: 6, priority: 4, impact: 2 });
	};

	/* 1. Redirection tests */

	// 1.2
	test('visiting change list route (a/changes/view) should redirect to dashboard if itil_modules feature is not enabled', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_FEATURE);
		await visit(`/changes/view`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in change list page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 1.3
	test('visiting change list route (a/changes/view) should load the route redirected to default filter if view_changes privilege is present', async function (assert) {
		await visit(`/changes/view`);

		assert.equal(currentURL(), `/changes/view/my_open`, 'Change list page rendered successfully');
	});

	// 1.4
	test('visiting change list route (a/changes/view) should redirect to dashboard if view_changes privilege is not present', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		await visit(`/changes/view`);

		assert.equal(
			currentURL(),
			'/dashboard/default',
			'Auto-redirected to the dashboard when landing in change list page'
		);
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	/* 2. Basic render tests */

	// 2.1
	test(`Land via url and check 'all' filter url, data, filter fields`, async function (assert) {
		prepareMockData(this);
		let filter = 'all';
		window.location.href = '/a/changes/all';
		let filterDataHash = getFilterData(this, filter);
		let EXPECTED_OBJ = {
			'all': {
				value: {
					'created_at': this.intl.t('fs.common.date.last_six_months')
				},
				count: 6
			},
		}
		const { value: expectedValue, count: expectedCount } = EXPECTED_OBJ[filter];

		await ChangesList.visitPageWithFilter({ view_id: filter });

		assert.equal(currentURL(), ChangesList.urls.all, `>>> Url is '${ChangesList.urls.all}' as expected`);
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
		await ChangesList.visitPageWithFilter({ view_id: 'all' });

		assert.equal(TcprList.table.numTableRows, 6, `6 matching results in the table as expected for all filters`);

		// 1. Apply filter operation
		await FormFields.selectSingle('status', 0); // Status = 'Open'
		await TcprList.clickPriorityCBUrgentChoice();
		await TcprList.clickImpactCBHighChoice();
		await TcprList.clickRiskCBMediumChoice();
		await TcprList.clickChangeTypeCBStandardChoice();
		await TcprList.clickApplyFilterBtn(); // Apply filter

		// 1.1 Query params check
		const { order_by: orderBy, order_type: orderType, query_hash } = urlSearchData(currentURL().replace(ChangesList.urls.all, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(orderBy, 'created_at', `After apply filter, filter param 'order_by' is 'created_at' as expected `);
		assert.equal(orderType, 'desc', `Filter param 'order_type' is 'desc' as expected`);

		let expected = { status: ['1'], priority: ['4'], impact: ['3'], risk: ['2'], change_type: ['2'], created_at: 'six_months' };

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});

		assert.equal(TcprList.table.numTableRows, 1, `1 matching results displayed after applying filter`);
	});

	// 2.3
	test("Should be able to choose 'IT' workspace and apply filters", async function (assert) {
		this.server.createList('change', 5, { status: 2, priority: 2 });

		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await FormFields.selectSingle('workspace_id', '0'); //Choose first option in dropdown list
		await TcprList.clickApplyFilterBtn(); // Apply filter

		assert.equal(FormFields.getPSDropdownSelectedTextByName('workspace_id'), 'IT\nIT', 'Workspace option is selected');

		const { query_hash } = urlSearchData(currentURL().replace(ChangesList.urls.all, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(queryHash[0].value, '2', 'Query param value for workspace is 2 as expected');
	});

	// 2.4 Empty states
	test('Should show new empty states when conditions are met', async function (assert) {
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
		this.server.get('/api/_/changes', {
			'changes': [],
			'meta': { 'offset': 0, 'has_next': false, 'editable_ids': [] }
		}); // empty response

		const mockResponseLoadSampleDataSuccess = {
			failed_modules: [],
			success_modules: ['change']
		}
		this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		await ChangesList.visitPageWithAllFilterAndDefaultQuery1();
		assert.ok(EmptyState.emptyStateVisible);
		assert.ok(EmptyState.emptyStateIllustrationVisible);
		assert.equal(EmptyState.emptyStateHeaderText, this.intl.t('fs.changes.empty_state.title'));
		assert.equal(EmptyState.emptyStateDescText, this.intl.t('fs.changes.empty_state.desc'));
		await EmptyState.clickLoadSampleData();
		assert.notOk(EmptyState.emptyStateVisible);
		assert.ok(TcprList.table.emptyStateExists, 'change page is loaded');
	});

	/* 3. Invalid filter cases */

	// 3.1
	test('Access an invalid view (404) via url and should auto-redirect to default view, along with failure toastr', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;
		this.server.get('/api/_/change-filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await ChangesList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), ChangesList.urls.myOpen, 'Auto-redirected to the default filter when landing in an invalid view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 3.2
	test('Access a forbidden view (403) via url and should auto-redirect to default view, along with failure toastr', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.Forbidden;
		this.server.get('/api/_/change-filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await ChangesList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), ChangesList.urls.myOpen, 'Auto-redirected to the default filter when landing in a forbidden view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	/* 4. Hidden filter cases */

	// 4.1
	test(`Check hidden filter ('unassigned + default_query=0')`, async function (assert) {
		await ChangesList.visitPageWithUnassignedFilterAndDefaultQuery0();
		let EXPECTED_OBJ = {
			'unassigned': {
				value: { 'created_at': this.intl.t('fs.common.date.last_six_months'), 'agent_id': [this.intl.t('fs.common.unassigned')] },
			}
		}

		const filter = 'unassigned';
		const { value: expectedValue } = EXPECTED_OBJ[filter];
		const filterDataHash = getFilterData(this, filter);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TcprList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 4.2
	test(`Check hidden filter ('all + default_query=1')`, async function (assert) {
		await ChangesList.visitPageWithAllFilterAndDefaultQuery1();

		let EXPECTED_OBJ = {
			'all': {
				value: { 'priority': '4', 'created_at': this.intl.t('fs.common.date.last_six_months') },
			}
		}

		const filter = 'all';
		const { value: expectedValue } = EXPECTED_OBJ[filter];
		const filterDataHash = getFilterData(this, filter);
		filterDataHash.push({ 'value': ['4'], 'condition': 'priority', 'operator': 'is_in', 'type': 'default' });

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TcprList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	/* 5. Auto navigation cases  */

	// 5.1
	test(`Should auto-navigate to the saved view from session storage, when trying to load '/a/changes'`, async function (assert) {
		const allViewData = { "changesListSelectedView": JSON.stringify({ view: "all" }) };
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allViewData));

		await ChangesList.visitPage();

		assert.equal(currentURL(), '/changes/view/all', 'Current url is spam as expected, from SS');
	});

	// 5.2
	test(`Should auto-navigate to the saved view with query params from session storage, when trying to load '/a/changes'`, async function (assert) {
		const allChangesViewData = {
			'changesListSelectedView': JSON.stringify({ view: "all" }),
			'changesListPageParams::1::1': JSON.stringify({ page: 1 }),
			'changesListQueryHash': JSON.stringify([{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }])
		};
		window.sessionStorage.setItem('storage:sessions/module-view', JSON.stringify(allChangesViewData));

		await ChangesList.visitPage();

		assert.ok(currentURL().startsWith('/changes/view/all'), 'Current url is all_changes as expected'); // all_changes with params
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TcprList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TcprList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});

	// 5.3
	test(`Should auto-navigate to the saved view from local storage, when trying to load '/a/changes'`, async function (assert) {
		window.localStorage.setItem('changesListSelectedView', JSON.stringify({ view: "all" }));

		await ChangesList.visitPage();

		assert.equal(currentURL(), '/changes/view/all', 'Current url is spam as expected, from LS');
	});

	// 5.4
	test(`Should auto-navigate to the saved view with query params from local storage, when trying to load '/a/changes'`, async function (assert) {
		const allChangesViewData = { view: 'all' };
		window.localStorage.setItem('changesListSelectedView', JSON.stringify(allChangesViewData));
		const allChangesHashData = [{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }];
		window.localStorage.setItem('changesListQueryHash', JSON.stringify(allChangesHashData));

		await ChangesList.visitPage();

		assert.ok(currentURL().startsWith('/changes/view/all'), 'Current url is all_changes as expected');
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TcprList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TcprList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});

	/* 6. Preferences, banners, data checks */

	// 6.1
	test(`Should show view query form based on user preference`, async function (assert) {
		window.localStorage.setItem('changesListViewQueryFormExpanded::1::1', false);

		await ChangesList.visitPage();
		assert.notOk(TcprList.filterPaneExists, 'filter pane not exists');

		await TcprList.clickFilterToggle();
		assert.ok(TcprList.filterPaneExists, 'Filter pane shown to the user');
		assert.equal(window.localStorage.getItem('changesListViewQueryFormExpanded::1::1'), 'true', 'preference key is updated in localStorage');
	});

	// 6.2
	test(`Should show trash banner in trash view`, async function (assert) {
		this.server.createList('change', 1, {status: 1, priority: 4, impact: 3, urgency: 3 }, 'asDeleted');

		await ChangesList.visitPageWithFilter({ view_id: 'deleted' });

		assert.notOk(TcprList.filterToggleExists, 'filter toggle not exists');
		assert.notOk(TcprList.filterPaneExists, 'filter pane not exists');

		assert.ok(TcprList.trashBanner, 'Trash banner only visible in trash view');

		assert.equal(TcprList.table.numTableRows, 1, `1 matching result in the table as expected for Trash filter`);

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		assert.notOk(TcprList.trashBanner, 'Trash banner not visible in any other view');
	});

	// 6.3
	test(`Should be able to change view by clicking one of the views in the view list and loading data accordingly`, async function (assert) {
		prepareMockData(this);
		await ChangesList.visitPageWithFilter({ view_id: 'my_open' });
		assert.ok(currentURL().startsWith('/changes/view/my_open'), 'Current url is new & my open view');

		assert.equal(TcprList.table.numTableRows, 2, `2 matching results in the table as expected for open filter`);

		await TcprList.burgerMenuTrigger();

		await TcprList.allViewLink();

		assert.equal(TcprList.table.numTableRows, 6, `6 matching results in the table as expected for all filter`);

		assert.ok(currentURL().startsWith('/changes/view/all'), 'Current url is all view as expected');
	});

	// 6.4
	test(`Should check custom date choices are rendering properly in change module to maintain legacy parity`, async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true };

		await ChangesList.visitPageWithFilter({ view_id: 'all' });

		const customDateField = await FormFields.getDataForField('cf_custom_date', true);
		const plannedStartField = await FormFields.getDataForField('planned_start_date', true);
		const plannedEndField = await FormFields.getDataForField('planned_end_date', true);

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
		// 4 changes
		for(let i = 1; i < 5; i++) {
			this.server.createList('change', 1, { status: 2, priority: i });
		}

		await ChangesList.visitPageWithFilter({ view_id: 'all' });

		let finalFirstRow;
		let initialFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', 'Priority');
		finalFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', this.intl.t('fs.common.dir_asc'));

		assert.notEqual(initialFirstRow, finalFirstRow);
	});

	// 7.2
	test('Should navigate to next page on pressing ArrowRight', async function (assert) {
		this.server.createList('change', 31, { status: 2, priority: 2 });
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await triggerKeyDown('Alt+ArrowRight');
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	// 7.3
	test('Should navigate to next page when selecting page no', async function (assert) {
		this.server.createList('change', 31, { status: 2, priority: 2 });
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.table.paginationButtons.objectAt(1).select();
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	//7.4 unsaved filter from legacy
	test('we have to show unsaved filter from legacy if user has any on first time we migrating', async function (assert) {
		this.server.get('/api/_/change-filters/:id', () => {
			return {
				change_filter: {
					id: "my_open",
					name: "New & My Open changes",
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
							{ "condition": "priority", "operator": "is_in", "value": [ "1", "2" ], "type": "default" },
							{ "condition": "risk", "operator": "is_in", "value": [ "1", "2" ], "type": "default" },
							{ "condition": "change_type", "operator": "is_in", "value": [ "1", "2" ], "type": "default" }
						],
						"meta": {}
					}
				}
			}
		});

		setCookies('changes_filter_name', 'my_open')

		await ChangesList.visitPage();

		const { query_hash } = urlSearchData(currentURL().replace(ChangesList.urls.myOpen, ''));
		const queryHash = JSON.parse(query_hash);

		let expected = { status: ['1', '2'], priority: ['1', '2'], agent_id: ['0', '-1'], risk: ['1', '2'], change_type: ['1', '2'], created_at: 'six_months' };

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});

		const statusField = TcprList.filterFieldsValue['status'];
		assert.equal(statusField[0], 'Open', 'Status field value should be equal to "Open".');
		assert.equal(statusField[1], 'Planning', 'Status field value should be equal to "Planning".');

		assert.ok(FormFields.isCheckBoxChecked('priority', 'Low'), 'Priority checkbox should be checked for "Low".');
		assert.ok(FormFields.isCheckBoxChecked('priority', 'Medium'), 'Priority checkbox should be checked for "Medium".');

		assert.ok(FormFields.isCheckBoxChecked('risk', 'Low'), 'Risk checkbox should be checked for "Low".');
		assert.ok(FormFields.isCheckBoxChecked('risk', 'Medium'), 'Risk checkbox should be checked for "Medium".');

		assert.ok(FormFields.isCheckBoxChecked('change_type', 'Minor'), 'Change Type checkbox should be checked for "Minor".');
		assert.ok(FormFields.isCheckBoxChecked('change_type', 'Standard'), 'Change Type checkbox should be checked for "Standard".');

		const agentField = TcprList.filterFieldsValue['agent_id'];
		assert.equal(agentField[0], this.intl.t('fs.common.me'), 'First agent field value should be equal to "fs.common.me".');
		assert.equal(agentField[1], this.intl.t('fs.common.unassigned'), 'Second agent field value should be equal to "fs.common.unassigned".');
		assert.equal(TcprList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_six_months'), 'Created at field should be equal to "six months".');

		deleteCookies('changes_filter_name');
	});

	// 7.5 Invalid Query param (Page number)
	test('Should navigate to first page when we send invalid page query param', async function (assert) {
		this.server.createList('change', 31, { status: 2, priority: 2 });

		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		window.location.href = '/a/changes/all?order_by=created_at&order_type=desc&page=3';

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await settled();

		let activeTablePage = document.querySelector("[data-test-id='pagination-active']");
		assert.equal(activeTablePage.innerText, '1', 'Auto-redirected to the first page in change list page');
	});


	/* 8. Bulk actions */

	// 8.1
	test('Should perform bulk actions - pick up all changes', async function (assert) {
		this.server.createList('change', 10, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.selectAll();
		await TcprList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.2
	test('Should perform bulk actions - pick up 2 changes', async function (assert) {
		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.3
	test('Should trigger pickup shortcut for selected rows - pick up 2 changes', async function (assert) {
		this.server.createList('change', 2, { status: 2, source: 2, priority: 2, is_editable: true });

		let successToastrSpy = spyFlashMessage('success');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await triggerKeyDown('@');
		await settled();

		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.4
	test('Should perform bulk actions - assign 2 changes', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });

		let successToastrSpy = spyFlashMessage('success');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.openAssignTo();
		await TcprList.bulkActions.groupsTab.objectAt(0).selectGroup();
		await TcprList.bulkActions.agentsTab.objectAt(0).selectAgent();
		assert.ok(successToastrSpy.calledOnce);
	});

	// 8.5
	test('Should perform bulk actions - delete 2 changes and restored successfully', async function (assert) {
		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.deleteEntity();
		assert.ok(TcprList.bulkActions.deleteConfirmModalExist, 'confirmation popup shows up');
		await TcprList.bulkActions.submitConfirmation();
		await settled();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.changes.errors.delete_success_message_plural_shortly", { count: 2 })}`);
	});

	// 8.6
	test('Should render table in workspace mode and show disabled move button', async function(assert) {
		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });

		await this.store.findAll('workspace');

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		assert.ok(TcprList.bulkActions.disabledMoveEntity('change').get());
	});

	// 8.7
	test('Should be able to trigger delete shortcut for 2 selected rows', async function (assert) {
		this.server.createList('change', 2, { status: 2, source: 2, priority: 2, is_editable: true });

		let successToastrSpy = spyFlashMessage('success');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await triggerKeyDown('#');
		await settled();

		assert.ok(successToastrSpy.calledOnce, '2 Changes deleted successfully');
	});

	// 8.8
	test('Should be able to open bulk actions failure modal on bulk delete action failure toaster click', async function (assert) {

		let failureToastrSpy = spyFlashMessage('danger');

		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });

		this.server.delete('/api/_/changes/delete-multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.server.db.changes.slice(0, 2).map((change) => change.displayId)]
					}
				]
			}
		}, 200);

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await TcprList.entityRow.objectAt(0).select();
		await TcprList.entityRow.objectAt(1).select();
		await TcprList.bulkActions.deleteEntity();
		assert.ok(TcprList.bulkActions.deleteConfirmModalExist, 'Delete confirmation popup shows up');
		await TcprList.bulkActions.submitConfirmation();
		await settled();

		assert.ok(failureToastrSpy.calledOnce, 'Unable to delete selected changes');

		await click('[class="flash-undo-action"] button'); // click on `2 CHN` hyperlink
		await settled();

		assert.ok(FailedItemsPage.isModalTitleVisible, 'Bulk delete action failed items page opened');
	});


	/* 9. Column customizer */

	//9.1
	test('Should able to freeze columns using column customizer', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();

		assert.equal(document.querySelectorAll('td.is-fixed-left').length, 4, 'Table contains 4 fixed columns');

		await ColumnCustomizer.openColumnCustomizer();
		await ColumnCustomizer.freezeColumn('assigned_to');
		await ColumnCustomizer.clickUpdateBtn();

		assert.equal(document.querySelectorAll('td.is-fixed-left').length, 5, 'After freezing "assign-to" column, table contains 5 fixed columns as expected');
	});


	/* 10. Error Cases */

	//10.1
	test('If search service is down, return 206 with search_error, redirect to default view, and use minimal params for pagination', async function (assert) {
		prepareMockData(this);
		let failureToastrSpy = spyFlashMessage('danger');

		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true
		});
		
		this.server.createList('change', 31, { status: 2, priority: 2 });

		let APIRequestCount = 0;
		let minimalParamsCalledForPagination = false;
		let workspaceIdIncluded = false;

		this.server.get('/api/_/changes', (schema, request) => {
			APIRequestCount++;
			
			const isCountCall = request.queryParams.only === 'count';
			if (isCountCall) {
				return new Response(200, {}, {
					changes: [],
					meta: {
						count: 31
					}
				});
			}

			// Check if minimal params (for pagination in fallback)
			const isMinimalParams = request.queryParams.filter === 'my_open' && 
				!request.queryParams.query_hash && 
				!request.queryParams.advanced_query_hash &&
				!request.queryParams.order_by &&
				request.queryParams.page === '2';

			if (isMinimalParams) {
				minimalParamsCalledForPagination = true;
				if (request.queryParams.workspace_id) {
					workspaceIdIncluded = true;
				}
				// Return 206 with search_error (search service still down)
				return new Response(206, {}, {
					changes: schema.db.changes.slice(30, 31),
					meta: {
						has_next: true,
						search_error: true
					}
				});
			}

			// First call: return 206 with search_error
			if (APIRequestCount === 1) {
				return new Response(206, {}, {
					changes: schema.db.changes.slice(0, 30),
					meta: {
						has_next: true,
						count: 31,
						search_error: true
					}
				});
			}

			return {
				changes: schema.db.changes,
				meta: {
					has_next: false
				}
			};
		});

		// 1. Visit page and verify 206 response handling
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr message is displayed when search service is down');
		assert.equal(currentURL(), '/changes/view/my_open', 'Navigated to default view after search service down');

		// 2. Navigate to page 2 and verify minimal params are used
		await TcprList.table.paginationButtons.objectAt(1).select();
		assert.ok(minimalParamsCalledForPagination, 'Minimal params are used for pagination in fallback mode');
		assert.ok(workspaceIdIncluded, 'workspace_id is included in minimal params for multi-workspace mode');
		assert.equal(APIRequestCount, 4, 'Four API calls were made - search down, count, pagination, pagination count');

		// 3. Switch to another view to verify fallbackDbModel is cleared
		await ChangesList.viewList.clickTrigger();
		await ChangesList.viewList.default.clickAllChanges();
		assert.equal(currentURL(), '/changes/view/all', 'Successfully navigated to all changes view, fallbackDb cleared');
	});

	//10.3
	test('Page should throw a failure toaster when changes list API returns 500', async function (assert) {
		const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

		this.server.get('/api/_/changes', (schema, request) => {
			if (request?.queryParams?.filter == 'all') {
				return new Response(+ERROR_TYPE, {}, { errors: [{ field: 'filter', code: 'invalid_value' }] });
			}
			return {
				changes: schema.db.changes,
				meta: {
					has_next: true
				}
			}

		});

		let dangerToastrSpy = spyFlashMessage('danger');
		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		assert.ok(dangerToastrSpy.calledOnce, 'Error toastr message is displayed as expected');
	});

	//10.4
	test('Page should display a generic error message for unhandled errors', async function(assert) {
		this.server.get('/api/_/changes', () => {
			return { errors: [{ field: 'unknown', code: 'unknown_error' }] };
		}, 500);

		let dangerToastrSpy = spyFlashMessage('danger');
		await ChangesList.visitPage();
		assert.ok(dangerToastrSpy.calledOnce, 'Generic error toastr message is displayed');
	});


	/* 11. Table Keyboard shortcuts */

	// 11.1
	test('Should perform bulk actions - delete 1 change via keyboard', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await performKeyboardActionForKeys(['x', '#']);
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tcpr_common.details.single_delete_success_message", { count: 1, module: this.intl.t('fs.modules.change') })}`, '1 Change has been deleted successfully');
	});

	// 11.2
	test('Should navigate to prev page with left-arrow keyboard shortcut', async function (assert) {
		this.server.createList('change', 61, { status: 2, priority: 2 });
		window.location.href = '/a/changes/all?order_by=created_at&order_type=desc&page=2';

		await ChangesList.visitPageWithFilter({ view_id: 'all' });
		await triggerKeyDown('Alt+ArrowLeft');
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 31, 'Navigated to previous page successfully');
	});

	// 11.3
	test('Should navigate to details page & open add note modal with "n" keyboard shortcut', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await triggerKeyDown('n');
		assert.ok(ChangesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.4
	test('Should navigate to details page & open add task modal with "t" keyboard shortcut', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await triggerKeyDown('t');
		assert.ok(ChangesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.5
	test('Should navigate to details page with enter keyboard shortcut', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await triggerKeyDown('Enter');
		assert.ok(ChangesList.navigatedToDetailsPage, 'Navigated to details page as expected');
	});

	// 11.6
	test('Should show hover card with space keyboard shortcut', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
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

	// 11.7
	skip('Should navigate to work calender and change module selected', async function (assert) {
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await ChangesList.openChangeCalender();
		await settled();
		await waitFor('#fullcalendar_container');
		assert.equal(currentURL(), '/calendar/work?agent_group_tab=agent&entity_type=change&user_id=1', 'Navigated to work calender page as expected');
	});

	// 11.8
	test('Should render Explore Change Management and navigate to change details page on click', async function (assert) {
		stubCurrentUser({
			...TEST_USER,
			isPlayGod: true,
			privileges: [...TEST_USER.privileges, 'admin_tasks']
		});
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: [...TEST_ACCOUNT.temp_features, 'onboarding_v3'],
			showRecommendedFeatures: true,
			subscription: {
				account_in_trail: true,
			}
		});
		this.server.createList('change', 1, { status: 1, source: 2, priority: 2 });
		await ChangesList.visitPage();
		await ChangesList.openExploreChangeManagement();
		assert.equal(currentURL(), '/changes/1?current_tab=details&source_page=list&topic=mitigate_risks', 'Navigated to details page as expected');
	});

	/* 12. Advanced filter cases */

	//12.1
	test('If ordered by field is not applicable anymore, default created date sort is applied', async function (assert) {
		prepareMockData(this);
		await ChangesList.visitPageWithFilter({ view_id: '40' });
		assert.equal(TcprList.table.sortDropdownSelected, 'Created Date', 'sort by field falls back to created date as expected');
	});

	//12.2
	test('If change_filter_v2 is enabled, move workspace bulk action should be handled in BG', async function (assert) {
		let workspaces = this.server.createList('workspace', 2);
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);

		this.store.pushPayload({ workspaces });

		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			showRecommendedFeatures: true,
			subscription: {
				account_in_trail: true,
			},
			workspaceOrderedIds: sortedIds
		});

		stubCurrentUser({
			...ESM_TEST_USER,
			userData: {
				privileged_workspaces: {
					view_changes: [1, 2, 3, 4],
					edit_changes: [1, 2, 3, 4],
					create_changes: [1, 2, 3, 4]
				}
			}
		});

		this.server.createList('change', 2, { status: 2, source: 2, priority: 2 });
		await ChangesList.visitPageWithFilter({ view_id: 'all' });

		let successToastrSpy = spyFlashMessage('success');
		await TcprList.selectAll();
		await ChangesList.viewList.moveWorkspace();

		// NEW SELECTORS for AlterWorkspace component
		const workspaceFieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
		const workspaceSelector = `[formserv-field-name="${workspaceFieldName}"] .ember-basic-dropdown-trigger`;

		await click(workspaceSelector);

		await click('.ember-power-select-option:nth-child(1)'); 

		await click('#move-form-submit > button');

		assert.ok(successToastrSpy.calledWithMatch('fs.changes.move_workspace.success_msg_shortly'));
	});

	test(`Should show BG job success message in delete forever action when change_filters_v2 is enabled`, async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			showRecommendedFeatures: true,
			subscription: {
				account_in_trail: true,
			}
		});

		this.server.createList('change', 1, {status: 1, priority: 4, impact: 3, urgency: 3 }, 'asDeleted');
		await ChangesList.visitPageWithFilter({ view_id: 'deleted' });

		let successToastrSpy = spyFlashMessage('success');
		await TcprList.selectAll();
		await TcprList.bulkActions.deleteForever();

		assert.ok(successToastrSpy.calledWithMatch('t:fs.changes.errors.delete_forever_success_shortly:()'));
	});
});
