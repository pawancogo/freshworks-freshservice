import moment from 'moment';
import window from 'ember-window-mock';
import Response from 'ember-cli-mirage/response';

import { module, test } from 'qunit';
import { currentURL, click, triggerEvent, waitFor, settled, find, waitUntil } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase';
import { triggerKeyDown } from 'ember-keyboard';

import resetStorages from 'ember-local-storage/test-support/reset-storage';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import errorResponses from 'freshservice/tests/lib/error-responses';
import { hiddenTktFiltersData } from 'freshservice/mirage/constants/module-tickets/list';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TicketsList from 'freshservice/tests/pages/components/module-tickets/list';
import ViewActions from 'freshservice/tests/pages/components/ui-components/common-module/view-actions';
import ViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/view-query-form';
import ColumnCustomizer from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-customizer';
import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';
import ExportModal from 'freshservice/tests/pages/components/ui-components/export-module-fields/export-module-fields';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';

import ModuleNamesForPirateLanguage from 'freshservice/tests/constants/module-names';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import GLOBAL_WS_FIELDS, { HR_WS_TICKET_FORM_FIELDS } from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';
import { camelize } from '@ember/string';
import { prepareEntityData } from 'freshservice/tests/integration/components/ui-components/common-module/alter-workspace/test-utils';


const TEST_USER = {
	preferences: { ticket_ui_preference: 'table', shortcuts_enabled: true },
	scopes: ['all_tickets'],
	privileges: ['manage_tickets', 'edit_ticket_properties', 'merge_or_split_ticket', 'reply_ticket', 'delete_ticket', 'manage_scenario_automation_rules'],
};

const ESM_TEST_USER = {
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: ['manage_tickets', 'edit_ticket_properties', 'merge_or_split_ticket', 'reply_ticket', 'delete_ticket', 'manage_scenario_automation_rules', 'move_tickets'],
	userData: {
		privileged_workspaces: {
			manage_tickets: [8, 11, 9, 12, 23],
			manage_scenario_automation_rules: [8, 11, 9, 12, 23],
			move_tickets: [8, 11, 9, 12, 23]
		},
	}
};

const TEST_USER_WITHOUT_PRIV = {
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: []
};

const TEST_ACCOUNT = {
	customTranslations: { module_names: ModuleNamesForPirateLanguage },
	temp_features: [],
	subscription: { subscription_plan: 'Enterprise' }
};

const ESM_TEST_ACCOUNT = {
	customTranslations: { module_names: ModuleNamesForPirateLanguage },
	isMultiWorkspaceMode: true,
};


const EMPTY_STATE_ACCOUNT = {
	customTranslations: { module_names: ModuleNamesForPirateLanguage },
	temp_features: [],
	subscription: {
		subscription_plan: 'Enterprise',
		account_in_trail: true
	},
	isSingleWsMode: true,
	NARegionSignup: true,
	hasAllTicketsData: false
}

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

async function performKeyboardActionForKeys(keys) {
	for(let i = 0; i < keys.length; i++) {
		await triggerKeyDown(keys[i]);
	}
	await waitFor('.toaster__message');
	await settled();
}

// NOTE:
// Default filters:
// 		'New & My Open Tickets', 'All Tickets', 'Service Requests', 'Incidents', 'All Unresolved Tickets', 'Tickets I Requested',
// 		"Tickets I'm Watching", 'Spam', 'Trash', 'Shared with Me'

const prepareMockData = ({ server }) => {
	server.createList('ticket', 1, { type: 'Incident', status: 2, priority: 3, impact: 2, urgency: 1 });
	server.createList('ticket', 1, { type: 'Incident', status: 2, priority: 4, impact: 3, urgency: 3 });
	server.createList('ticket', 1, { type: 'Incident', status: 3, priority: 4, impact: 2, urgency: 3 });
	server.createList('ticket', 1, { type: 'Incident', status: 5, priority: 4, impact: 2, urgency: 3 });
	server.createList('ticket', 3, { type: 'Service Request', status: 3, priority: 4, impact: 2, urgency: 3 });
	server.createList('ticket', 2, { type: 'Incident', status: 2, priority: 4, impact: 2, urgency: 1 }, 'asSpam');
	server.createList('ticket', 2, { type: 'Incident', status: 2, priority: 4, impact: 2, urgency: 1 }, 'asDeleted');
};
const EXPECTED = {
	// No filter pane to verify the below filter params
	'spam': { value: {}, count: 2 },
	'deleted': { value: {}, count: 2 },
	'monitored_by': { value: {} },
	'ticket_shared_with_me': { value: {} },
};
const getFilterData = ({ server }, filter) => server.schema.ticketFilters.find(filter)?.query_hash || [];
const FILTER_DATA = (context) => ({
	'new_and_my_open': getFilterData(context, 'new_and_my_open'),
	'all_tickets': getFilterData(context, 'all_tickets'),
	'incidents': getFilterData(context, 'incidents'),
	'service_requests': getFilterData(context, 'service_requests'),
	'unresolved': getFilterData(context, 'unresolved'),
	'requested_by_me': getFilterData(context, 'requested_by_me'),
	'spam': getFilterData(context, 'spam'),
	'deleted': getFilterData(context, 'deleted'),
	'open': hiddenTktFiltersData['open']?.query_hash || []
});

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
const setupDefaultFields = (context, allFields = false) => {
	context.server.get('/api/_/ticket_form_fields', () => {
		return {
			ticket_fields: allFields ? ticketFormFields : ticketFormFields.filter(f => f.default_field), // Considering only default fields
			meta: {},
		};
	});
};

module('Acceptance | Component | module-tickets/list/table', function (hooks) {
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
		setupKbase((k) => k, (k) => k);

		this.store = this.owner.lookup('service:store');

		this.owner.lookup('service:moment').setLocale('en');

		// Prepare data for the page
		this.server.loadFixtures('ticket-filters');
		this.server.loadFixtures('ticket-form-fields');
		this.server.loadFixtures('ticket-table-headers');

		setupDefaultFields(this);

		clearStorages();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:currentAccount');
		clearStorages();
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentUser');
	});

	// 0. Base priv check
	test(`Should redirect to dashboard, when accessing tickets list page without 'manage_tickets' priv`, async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER_WITHOUT_PRIV); // no priv

		await TicketsList.visitPage(); 						// land in '/tickets'

		assert.equal(currentURL(), '/dashboard/default', 'Auto-redirected to the dashboard when landing in tickets list page with priv');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.not_allowed')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 1.
	test(`Land via url and check 'all_tickets' filter url, data, filter fields`, async function (assert) {
		prepareMockData(this);

		let EXPECTED_OBJ = {
			'all_tickets': {
				value: { 'created_at': this.intl.t('fs.common.date.last_six_months') },
				count: 7
			},
		}

		let filter = 'all_tickets';
		const { value: expectedValue, count: expectedCount } = EXPECTED_OBJ[filter];
		let filterDataHash = FILTER_DATA(this)[filter];

		await TicketsList.visitPageWithFilter({ view_id: filter }); // land in '/tickets/view/all_tickets'

		assert.equal(currentURL(), TicketsList.urls.allTickets, `>>> Url is '${TicketsList.urls.allTickets}' as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount, `${expectedCount} matching results in the table as expected`); // all combinations are present in the table

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 2. Navigate default filters via view-list pane
	test(`Check default filters via view-list navigation`, async function (assert) {
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser({ ...ESM_TEST_USER, scopes: ['assigned_tickets'] }); // scope overridden to get requested-by-me banner
		prepareMockData(this);

		await TicketsList.visitPage(); // land in '/tickets'

		/* ---- 0. Default url check ----- */

		assert.equal(currentURL(), TicketsList.urls.newAndMyOpen,
			`>>> Landing in '/tickets' auto-redirects to the default url '/tickets/view/new_and_my_open' as expected`
		);

		/* ---- 1. Navigate to New and My Open, via search ----- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.searchFor('New and My Open');
		await TicketsList.viewList.default.clickNewAndMyOpen();
		let EXPECTED_OBJ = {
			'new_and_my_open': {
				value: { 'status': ['Open'], 'responder_id': [], 'created_at': this.intl.t('fs.common.date.last_six_months') },
				count: 4
			}
		}

		let filter = 'new_and_my_open';
		const { value: expectedValue1, count: expectedCount1 } = EXPECTED_OBJ[filter];
		let filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.newAndMyOpen, `>>> Url is '${TicketsList.urls.newAndMyOpen}' as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount1, `${expectedCount1} matching results in the table as expected`);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue1[condition],
				`Filter data : '${condition}' field has '${expectedValue1[condition]}' value as expected`
			);
		});


		/* ---- 2. Navigate to All Tickets ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickAllTickets();

		EXPECTED_OBJ = {
			'all_tickets': {
				value: { 'created_at': this.intl.t('fs.common.date.last_six_months') },
				count: 7
			},
		}

		filter = 'all_tickets';
		const { value: expectedValue2, count: expectedCount2 } = EXPECTED_OBJ[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.allTickets, `>>> Url is '${TicketsList.urls.allTickets}' as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount2, `${expectedCount2} matching results in the table as expected`); // all combinations are present in the table

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue2[condition],
				`Filter data : '${condition}' field has '${expectedValue2[condition]}' value as expected`
			);
		});


		/* ---- 3. Navigate to Service Requests ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickServiceRequests();

		EXPECTED_OBJ = {'service_requests': {
			value: { 'ticket_type': 'Service Request', 'created_at': this.intl.t('fs.common.date.last_six_months') },
			count: 3
		}}


		filter = 'service_requests';
		const { value: expectedValue3, count: expectedCount3 } = EXPECTED_OBJ[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.serviceRequests, `>>> Url is '${TicketsList.urls.serviceRequests} as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount3, `${expectedCount3} matching results in the table as expected`); // only SR

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue3[condition],
				`Filter data : '${condition}' field has '${expectedValue3[condition]}' value as expected`
			);
		});


		/* ---- 4. Navigate to Incidents ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickIncidents();
		EXPECTED_OBJ = {'incidents': {
			value: { 'ticket_type': 'Incident', 'created_at': this.intl.t('fs.common.date.last_six_months') },
			count: 4
		}}

		filter = 'incidents';
		const { value: expectedValue4, count: expectedCount4 } = EXPECTED_OBJ[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.incidents, `>>> Url is '${TicketsList.urls.incidents}' as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount4, `${expectedCount4} matching results in the table as expected`); // only Inc

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue4[condition],
				`Filter data : '${condition}' field has '${expectedValue4[condition]}' value as expected`
			);
		});


		/* ---- 5. Navigate to All Unresolved Tickets ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickUnresolved();

		EXPECTED_OBJ = {'unresolved': {
			value: { 'status': [this.intl.t('fs.common.all_unresolved')], 'created_at': this.intl.t('fs.common.date.last_six_months') },
			count: 6
		}}

		filter = 'unresolved';
		const { value: expectedValue5, count: expectedCount5 } = EXPECTED_OBJ[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.unresolved, `>>> Url is '${TicketsList.urls.unresolved}' as expected`);
		assert.equal(TicketsList.numTableRows, expectedCount5, `${expectedCount5} matching results in the table as expected`); // only unresolved

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue5[condition],
				`Filter data : '${condition}' field has '${expectedValue5[condition]}' value as expected`
			);
		});

		/* ---- 6. Navigate to Tickets I Requested, via search ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.searchFor('Tickets I Requested');
		await TicketsList.viewList.default.clickRequestedByMe();
		EXPECTED_OBJ = {'requested_by_me': {
			value: { 'requester_id': ['FSAgent1 Star'], 'created_at': this.intl.t('fs.common.date.last_six_months') }
		}}

		filter = 'requested_by_me';
		const { value: expectedValue6 } = EXPECTED_OBJ[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.requestedByMe, `>>> Url is '${TicketsList.urls.requestedByMe}' as expected`);
		assert.ok(TicketsList.filterPaneExists, 'Filter pane exists as expected');

		filterDataHash.forEach(({ condition/*, operator, value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue6[condition],
				`Filter data : '${condition}' field has '${expectedValue6[condition]}' value as expected`
			);
		});


		/* ---- 7. Navigate to Spam ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickSpam();

		filter = 'spam';
		const { count: expectedCount7 } = EXPECTED[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.spam, `>>> Url is '${TicketsList.urls.spam}' as expected`);
		assert.equal(TicketsList.spamTrashBannerText, this.intl.t('fs.tickets.spam_banner')); // banner check
		assert.equal(TicketsList.numTableRows, expectedCount7,
			`${expectedCount7} matching results in the table as expected`); // only spam
		assert.notOk(TicketsList.filterToggleExists, 'Filter toggle does not exist as expected');
		assert.notOk(TicketsList.filterPaneExists, 'Filter pane does not exist as expected');


		/* ---- 8. Navigate to Trash ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickTrash();

		filter = 'deleted';
		const { count: expectedCount8 } = EXPECTED[filter];
		filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(currentURL(), TicketsList.urls.deleted, `>>> Url is '${TicketsList.urls.deleted}' as expected`);
		assert.equal(TicketsList.spamTrashBannerText, this.intl.t('fs.tickets.trash_banner')); // banner check
		assert.equal(TicketsList.numTableRows, expectedCount8,
			`${expectedCount8} matching results in the table as expected`); // only deleted
		assert.notOk(TicketsList.filterToggleExists, 'Filter toggle does not exist as expected');
		assert.notOk(TicketsList.filterPaneExists, 'Filter pane does not exist as expected');


		/* ---- 9. Navigate to Tickets I'm Watching ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickMonitoredBy();

		filter = 'monitored_by';

		assert.equal(currentURL(), TicketsList.urls.monitoredBy, `>>> Url is '${TicketsList.urls.monitoredBy}' as expected`);
		assert.ok(TicketsList.filterToggleExists, 'Filter toggle exists as expected');
		assert.ok(TicketsList.filterPaneExists, 'Filter pane exists as expected');


		/* ---- 10. Navigate to Tickets Shared with Me, via search ---- */

		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.searchFor('Shared with me');
		await TicketsList.viewList.default.clickSharedWithMe();

		filter = 'ticket_shared_with_me';

		assert.equal(currentURL(), TicketsList.urls.ticketSharedWithMe, `>>> Url is '${TicketsList.urls.ticketSharedWithMe}' as expected`);
		assert.notOk(TicketsList.filterToggleExists, 'Filter toggle does not exist as expected');
		assert.notOk(TicketsList.filterPaneExists, 'Filter pane does not exist as expected');
	});

	// 3. View list star, unstar operations
	test('Check star, unstar operations in view list pane', async function (assert) {
		let successToastrSpy = spyFlashMessage('success');

		await TicketsList.visitPage(); // land in '/tickets'
		await TicketsList.viewList.clickTrigger();

		assert.notOk(TicketsList.viewList.starred.isListVisible, 'Starred list is not visible, as there are no starred views'); // not starred items at initial

		/* Star */
		await TicketsList.viewList.starred.starAllTickets();

		assert.ok(TicketsList.viewList.starred.isListVisible, 'Starred list is visible');
		assert.ok(TicketsList.viewList.starred.isAllTicketsStarred, 'All tickets view is starred now');
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.common.module_views.starred')),
			'Success toastr message is displayed on successful update'
		);

		/* Un star */
		await TicketsList.viewList.starred.unstarAllTickets();

		assert.notOk(TicketsList.viewList.starred.isListVisible, 'Starred list is not visible, as there are no starred views anymore');
		assert.notOk(TicketsList.viewList.starred.isAllTicketsUnStarred, 'All tickets view is unstarred now');
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.common.module_views.unstarred')),
			'Success toastr message is displayed on successful update'
		);
	});

	// 4. Basic apply filter operation check
	test('Apply filter operation + custom view creation - basic checks', async function (assert) {
		stubCurrentAccount({...TEST_ACCOUNT, features: ['department_search'] });

		let successToastrSpy = spyFlashMessage('success');
		prepareMockData(this);

		await TicketsList.visitPageWithFilter({ view_id: 'all_tickets' });
		assert.equal(TicketsList.numTableRows, 7, 'All tickets : 7 matching results as expected'); // All combinations are present in the table

		// 1. Apply filter operation
		await FormFields.selectSingle('status', '1'); 		// Status = open
		await TicketsList.clickApplyFilterBtn(); 					// Apply filter

		assert.equal(TicketsList.numTableRows, 2, 'All tickets + {status=open} filter : 2 matching results as expected');

		await TicketsList.clickPriorityCBUrgentChoice();  // Priority = Urgent
		await TicketsList.clickApplyFilterBtn(); 				  // Apply filter

		assert.equal(TicketsList.numTableRows, 1, 'All tickets + {status=open, priority=urgent} filters : 1 matching results as expected');

		await TicketsList.clickImpactCBHighChoice(); 			// Impact = High
		await TicketsList.clickApplyFilterBtn(); 		 			// Apply filter

		assert.equal(TicketsList.numTableRows, 1, 'All tickets + {status=open, priority=urgent, impact=high} filters : 1 matching results as expected');

		await TicketsList.clickUrgencyCBMediumChoice(); 	// Urgency = Medium
		await TicketsList.clickApplyFilterBtn(); 		 			// Apply filter

		assert.equal(TicketsList.numTableRows, 0, 'All tickets + {status=open, priority=urgent, impact=high, urgency=medium} filters : 0 matching results as expected');

		// 1.1 Query params check
		const { order_by: orderBy, order_type: orderType, query_hash } = urlSearchData(currentURL().replace(TicketsList.urls.allTickets, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(orderBy, 'created_at', `After apply filter, filter param 'order_by' is 'created_at' as expected `);
		assert.equal(orderType, 'desc', `Filter param 'order_type' is 'desc' as expected`);

		let expected = { status: ['2'], priority: ['4'], impact: ['3'], urgency: ['2'], created_at: 'six_months' };

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});

		// 1.2 Dirty state checks
		assert.ok(TicketsList.viewList.isTriggerDirty, 'Filter name is in modified state as expected');
		assert.equal(TicketsList.viewList.triggerActionBtns.length, 2, 'Two actions buttons are present as expected');

		const actualActionButtonsText = TicketsList.viewList.triggerActionBtns.mapBy('text');
		expected = [this.intl.t('fs.form.button.save_as'), this.intl.t('fs.common.discard_changes')];

		assert.deepEqual(actualActionButtonsText, expected, `Action buttons are ${expected}, as expected`);

		// 2. Create custom view via Save-as btn
		await TicketsList.viewList.clickTriggerActionBtnSaveAs();
		await TicketsList.viewList.clickViewSaveAsFormSubmitBtn(); // with default name of 'Copy of X'

		expected = `${this.intl.t('fs.common.copy_of')} ${this.intl.t('fs.common.module_views.default_views.all_tickets' ,{"module":`${this.intl.t('fs.modules.Tickets')}`})}`;

		assert.equal(currentURL(), '/tickets/view/3',
			`Auto redirected to the new view ('/tickets/view/3') on custom-view creation success, as expected`); // since the visibility='all-agents'
		assert.equal(TicketsList.currentViewName, expected, `New view name is '${expected}', as expected`);
		assert.ok(
			successToastrSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')),
			'Success toastr message is displayed on successful custom view creation'
		);

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
    assert.ok(ViewActions.deleteModalExists);
    await ViewActions.perform.deleteView();
    await settled();
    assert.equal(currentURL(), TicketsList.urls.newAndMyOpen);
	});

	// 5. Access invalid view via url
	test('Access an invalid view (404) via url and should auto-redirect to default view, along with failure toastr', async function(assert){
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;
		this.server.get('/api/_/ticket_filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await TicketsList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), TicketsList.urls.newAndMyOpen, 'Auto-redirected to the default filter when landing in an invalid view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 6. Access forbidden view via url
	test('Access a forbidden view (403) via url and should auto-redirect to default view, along with failure toastr', async function(assert){
		let failureToastrSpy = spyFlashMessage('danger');
		const ERROR_TYPE = HTTP_STATUS_CODES.Forbidden;
		this.server.get('/api/_/ticket_filters/:id', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await TicketsList.visitPageWithFilter({ view_id: 'some_invalid_non_existent_view' });

		assert.equal(currentURL(), TicketsList.urls.newAndMyOpen, 'Auto-redirected to the default filter when landing in a forbidden view');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 7. Custom view created, with no access allowed
	test('Access view with no access priv and should auto-redirect to default view, along with failure toastr', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		this.server.post(
			'/api/_/ticket_filters',
			(schema, request) => schema.create('ticket-filter', { ...JSON.parse(request.requestBody), visibility: 3, userId: 999999 })
		);

		await TicketsList.visitPageWithFilter({ view_id: 'all_tickets' });
		await FormFields.selectSingle('status', '1'); 							// Status = open
		await TicketsList.clickApplyFilterBtn(); 										// Apply filter
		await TicketsList.viewList.clickTriggerActionBtnSaveAs();		// Create custom view
		await TicketsList.viewList.clickViewSaveAsFormSubmitBtn();	// Custom view created, but has access issue as per above mock response

		assert.equal(currentURL(), TicketsList.urls.newAndMyOpen,
			'Auto-redirected to the default filter when the created custom-view has no access to the current user');
		assert.ok(
			failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.generic_error')),
			'Failure toastr message is displayed as expected'
		);
	});

	// 8.1 Default query = 0
	test(`Check hidden filter ('Open + default_query=0')`, async function(assert){
		prepareMockData(this);

		await TicketsList.visitPageWithOpenFilterAndDefaultQuery0(); // 	'/a/tickets/view/open?default_query=0'
		let EXPECTED_OBJ = {'open': {
			value: { 'status': ['Open'], 'created_at': this.intl.t('fs.common.date.last_six_months') },
			count: 2
		}}

		const filter = 'open';
		const { value: expectedValue, count: expectedCount } = EXPECTED_OBJ[filter];
		const filterDataHash = FILTER_DATA(this)[filter];

		assert.equal(TicketsList.numTableRows, expectedCount, `${expectedCount} ${filter} tickets present in the table, as expected`);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 8.2 Default query = 1
	test(`Check hidden filter ('Unresolved + default_query=1')`, async function(assert){
		prepareMockData(this);

		// Hidden filter = Unresolved + Urgent-priority tkts
		await TicketsList.visitPageWithUnresolvedFilterAndDefaultQuery1(); // 	'/a/tickets/view/unresolved?default_query=1&query_hash=...'

		let EXPECTED_OBJ = {'unresolved': {
			value: { 'status': [this.intl.t('fs.common.all_unresolved')], 'created_at': this.intl.t('fs.common.date.last_six_months') },
			count: 6
		}}

		const filter = 'unresolved';
		const { value: expectedValue } = EXPECTED_OBJ[filter];
		let filterDataHash = FILTER_DATA(this)[filter];
		filterDataHash.push({ "value": ["4"], "condition": "priority", "operator": "is_in", "type": "default" });

		assert.equal(TicketsList.numTableRows, 5, `5 unresolved+urgent-priority tickets present in the table, as expected`);

		filterDataHash.forEach(({ condition/*, operator , value */ }) => {
			let actualValue = TicketsList.filterFieldsValue[condition];
			assert.deepEqual(actualValue, expectedValue[condition],
				`Filter data : '${condition}' field has '${expectedValue[condition]}' value as expected`
			);
		});
	});

	// 9.1 Session storage query params check
	test(`Should auto-navigate to the saved view from session storage, when trying to load '/a/tickets'`, async function (assert) {

		// Mock data in sessionStorage (view: 'spam')
		const spamViewData = { "ticketsListSelectedView": JSON.stringify({ view: "spam" }) };
		window.sessionStorage.setItem('storage:sessions/tickets', JSON.stringify(spamViewData));

		await TicketsList.visitPage();	// land in '/tickets'

		assert.equal(currentURL(), '/tickets/view/spam', 'Current url is spam as expected, from SS');
	});

	// 9.2
	test(`Should auto-navigate to the saved view with query params from session storage, when trying to load '/a/tickets'`, async function (assert) {

		// Mock data in sessionStorage (view: 'all_tickets', params:created_at='Last 2 Months')
		const allTicketsViewData = {
			"ticketsListSelectedView": JSON.stringify({ view: "all_tickets" }),
			"ticketsListPageParams::1::1": JSON.stringify({ page: 1 })
		};
		const allTicketsHashData = { ticketsListQueryHash: JSON.stringify([{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }]) };
		window.sessionStorage.setItem('storage:sessions/tickets', JSON.stringify(allTicketsViewData));
		window.sessionStorage.setItem('storage:sessions/module-view',JSON.stringify(allTicketsHashData));

		await TicketsList.visitPage();	// land in '/tickets'

		assert.ok(currentURL().startsWith('/tickets/view/all_tickets'), 'Current url is all_tickets as expected'); // all_tickets with params
		assert.ok(TicketsList.viewList.isTriggerDirty, 'Filter name is in modified state as expected');
		assert.equal(TicketsList.viewList.triggerActionBtns.length, 2, 'Two actions buttons are present as expected');
		assert.equal(TicketsList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TicketsList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TicketsList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});

	// 10.1 Local storage query params check
	test(`Should auto-navigate to the saved view from local storage, when trying to load '/a/tickets'`, async function (assert) {

		// Mock data in localStorage (view: 'spam')
		const spamViewData = { view: 'spam' };
		window.localStorage.setItem('ticketsListSelectedView', JSON.stringify(spamViewData));

		await TicketsList.visitPage();	// land in '/tickets'

		assert.equal(currentURL(), '/tickets/view/spam', 'Current url is spam as expected, from LS');
	});

	// 10.2
	test(`Should auto-navigate to the saved view with query params from local storage, when trying to load '/a/tickets'`, async function (assert) {

		// Mock data in localStorage (view: 'all_tickets', params:created_at='Last 2 Months')
		const allTicketsViewData = { view: 'all_tickets' };
		window.localStorage.setItem('ticketsListSelectedView', JSON.stringify(allTicketsViewData));
		const allTicketsHashData = [{ value: 'two_months', condition: 'created_at', operator: 'is_greater_than', type: 'default' }];
		window.localStorage.setItem('ticketsListQueryHash', JSON.stringify(allTicketsHashData));

		await TicketsList.visitPage();	// land in '/tickets'

		assert.ok(currentURL().startsWith('/tickets/view/all_tickets'), 'Current url is all_tickets as expected'); // all_tickets with params
		assert.ok(TicketsList.viewList.isTriggerDirty, 'Filter name is in modified state as expected');
		assert.equal(TicketsList.viewList.triggerActionBtns.length, 2, 'Two actions buttons are present as expected');
		assert.equal(TicketsList.filterFieldsValue['created_at'], this.intl.t('fs.common.date.last_two_months'), `'created_at' filter is set as 'Last 2 months' as expected from SS`);
		assert.ok(TicketsList.isFilterRestBtnVisible, 'Filter reset button is visible as expected, since the filter is dirty now');
		assert.ok(TicketsList.isApplyFilterBtnDisabled, 'Apply filter button is disabled as expected');
	});

	// 11
	test('Apply filter with all fields and perform discard action', async function (assert) {
		let model = {};
		let MOCK_DATA = {
			// responder_id: { value: [], assertValue: ['-1', '0'], default: true },
			created_at: { value: this.intl.t('fs.common.date.time_period'), type: 'date_range', modelValue: moment().toISOString(), assertValue: '' },
			// cf_cust_date_only: { value: 'Select Time Period', type: 'date_range' },
			category: { value: 'Hardware', type: 'single_select' },
			sub_category: { value: 'Computer', type: 'single_select' },
			item_category: { value: 'Mac', type: 'single_select' },
			cf_sec_3_dep_1_l1: { value: 'category 1', type: 'single_select' },
			cf_sec_3_dep_1_l2: { value: 'subcategory 1', type: 'single_select' },
			cf_sec_3_dep_1_l3: { value: 'item 1', type: 'single_select' },
			// cf_sec_3_dep_1_l3: { value: 'In the last', type: 'single_select' },
			// cf_sec_3_cb_1: { value: 'Selected', type: 'single_select' },
			source: { value: ['Email'], type: 'multi_select', modelValue: 'Email', assertValue: ['1'] },
			status: { value: [2], type: 'multi_select', modelValue: 2, assertValue: ['2', '4'] },
			priority: { value: [4], modelValue: 4, type: 'checkbox', textValue: 'High', assertValue: ['3'] },
			impact: { value: [3], modelValue: 3, type: 'checkbox', textValue: 'High', assertValue: ['3'] },
			urgency: { value: [3], modelValue: 3, type: 'checkbox', textValue: 'High', assertValue: ['3'] },
			// department: { value: 'HR', 'IT'], type: 'multi_select' },
			cf_lf_department_custom_lookup: { value: ['HR'], type: 'multi_select_autocomplete', modelValue: 'HR' }
		};

		Object.keys(MOCK_DATA).forEach(function(key) {
			model[key] = MOCK_DATA[key]['modelValue'] || MOCK_DATA[key]['value'];
		});

		setupDefaultFields(this, true);

		this.server.createList('ticket', 10, { type: 'Incident', ...model });

		stubCurrentAccount({
			...TEST_ACCOUNT,
			features: ['department_search']
		});

		await TicketsList.visitPage();

		let name;
		for(name in MOCK_DATA) {

			let type = MOCK_DATA[name]['type'];
			let value = MOCK_DATA[name]['value'];

			switch(type) {
				case 'date_range':
					await FormFields.selectSingleByText(name, value);
					await ViewQueryForm.dateRange.open();
					await ViewQueryForm.dateRange.select();
					assert.equal(FormFields.getPSDropdownSelectedTextByName(name), value);
				break;
				case 'single_select':
					await FormFields.selectSingleByText(name, value);
					assert.equal(FormFields.getPSDropdownSelectedTextByName(name), value);
				break;
				case 'multi_select':
					for(let i = 0; i < value.length; i++) {
						if(typeof value[i] === 'number') {
							await FormFields.selectSingle(name, value[i]);
						} else {
							await FormFields.selectSingleByText(name, value[i]);
							assert.equal(FormFields.getPSMultiSelectTextsByName(name), value.join(','));
						}
					}
				break;
				case 'multi_select_autocomplete':
					for(let i = 0; i < value.length; i++) {
						await FormFields.autocompleteSelectMultipleByText(name, value[i]);
					}
					assert.equal(FormFields.getPSMultiSelectTextsByName(name), value.join(','));
				break;
				case 'checkbox': {
					let input = await FormFields.clickCheckbox(name, MOCK_DATA[name]['textValue']);
					assert.ok(FormFields.isCheckBoxChecked(input));
					break;
				}
			}
		}

		await ViewQueryForm.applyFilter();

		const { order_by: orderBy, order_type: orderType, query_hash } = urlSearchData(currentURL().replace(TicketsList.urls.newAndMyOpen, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(orderBy, 'created_at');
		assert.equal(orderType, 'desc');

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = MOCK_DATA[condition] && MOCK_DATA[condition]['assertValue'];
			if(expectedValue) {
				assert.deepEqual(actualValue, expectedValue);
			}
		});

		await ViewActions.perform.discardChanges();
		assert.equal(currentURL(), '/tickets/view/new_and_my_open');
	});

	// 12
	test('Should render table view in workspace mode & load respective workspace fields when switching workspace', async function (assert) {
		prepareMockData(this);

		this.server.get('/api/_/ticket_form_fields', (schema, request) => {
			if(request.params.id === '8') {
				return { meta: { visible_type_field: 'true' }, ticket_fields: HR_WS_TICKET_FORM_FIELDS };
			}
			return { meta: { visible_type_field: 'true' }, ticket_fields: GLOBAL_WS_FIELDS };
		});

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await TicketsList.visitPage();
		assert.equal(currentURL(), '/tickets/view/new_and_my_open');

		await FormFields.selectSingleByText('workspace_id', 'HR');
		assert.equal(FormFields.getPSDropdownSelectedTextByName('workspace_id', { scope: '.ws-name' }), 'HR Admin');
	});

	// 13
	test('Should show table with selected fixed columns and perform hover action for them', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		this.server.get('/api/_/ticket_form_fields', (schema, request) => {
			if(request.params.id === '8') {
				return { meta: { visible_type_field: 'true' }, ticket_fields: HR_WS_TICKET_FORM_FIELDS };
			}
			return { meta: { visible_type_field: 'true' }, ticket_fields: GLOBAL_WS_FIELDS };
		});

		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		await TicketsList.visitPage();

		await ColumnCustomizer.openColumnCustomizer();
		await ColumnCustomizer.freezeColumn('ticket_subject');
		await ColumnCustomizer.freezeColumn('assigned_to');
		await ColumnCustomizer.clickUpdateBtn();

		assert.equal(document.querySelectorAll('.is-fixed-left').length, 10);

		// requester hover card check
    await triggerEvent('.requester-cell-name', 'mouseenter');
    assert.ok(TableCells.requesterCard.exists);
    assert.notOk(TableCells.requesterCard.contentExists); // check
    await TableCells.requesterCard.close();
    // subject hover card check
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.ok(TableCells.subjectCard.exists);
    assert.ok(TableCells.subjectCard.contentExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');
    // assign-to dropdown check
		assert.dom('.agent-group-trigger').exists({ count: 1 });
		await click('.agent-group-trigger');
		assert.dom('.agent-group-content').exists({ count: 1 });
		await click('.agent-group-trigger');
		assert.dom('.agent-group-content').exists({ count: 0 });
		// toggle sidebar
		assert.dom('.module-view-query-form').exists({ count: 1 });
		await ViewQueryForm.toggleSidebar();
		assert.dom('.module-view-query-form').exists({ count: 0 });
		// go to details page
		let rows = document.querySelectorAll('.et-tr');
		await click(rows[1]);
	});

	// 14
	test('Should perform export action', async function (assert) {
		let successToastrSpy = spyFlashMessage('success');
		prepareMockData(this);

		stubCurrentUser({ 
			...ESM_TEST_USER, 
			privileges: [ ...ESM_TEST_USER.privileges, 'export_tickets'], 
			userData: { ...ESM_TEST_USER.userData, privileged_workspaces: {...ESM_TEST_USER.userData.privileged_workspaces, export_tickets: [1]}} 
		});

		await TicketsList.visitPage();

		await TicketsList.openExportModal();
		assert.ok(ExportModal.form.exists);
		await ExportModal.form.performExport();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t('fs.common.export_fields.success_msg')));
	});

	test('Should perform sort actions', async function (assert) {
		// 4 tickets
		for(let i = 1; i < 5; i++) {
			this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: i }, 'withResponder', 'withRequester');
		}

		await TicketsList.visitPage();

		let finalFirstRow;
		let initialFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', 'Priority');
		finalFirstRow = document.querySelector('.priority-result').innerText.trim();
		await FormFields.selectBasicDropdown('table-sort-default-dropdown', this.intl.t('fs.common.dir_asc'));

		assert.notEqual(initialFirstRow, finalFirstRow);
	});

	// Bulk actions
	test('Should perform bulk actions - close 1 ticket', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.closeEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t("fs.tickets.close_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })));
	});

	test('Should perform bulk actions - close 2 tickets', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.closeEntity();
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t("fs.tickets.close_success_message_shortly", { count: 2, module: this.intl.t('fs.modules.Tickets') })));
	});

	test('Should perform bulk actions - mark as spam 1 ticket', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.markEntityAsSpam();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tickets.spam_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })}`);
	});

	test('Should perform bulk actions - mark as spam 2 tickets', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.markEntityAsSpam();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tickets.spam_shortly_success_message", { count: 2, module: this.intl.t('fs.modules.Tickets') })}`);
	});

	test('Should perform bulk actions - delete 1 ticket', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		let restoreActionCalled = false;
		this.server.put('/api/_/tickets/:id/restore', async () => {
			restoreActionCalled = true;
			return {}
		}, 200);

		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.deleteEntity();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tickets.delete_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })}`);
	});

	test('Should perform bulk actions - delete 2 tickets', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openSubMenu();
		await TicketsList.bulkActions.deleteEntity();
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tickets.delete_success_message_shortly", { count: 2, module: this.intl.t('fs.modules.Tickets') })}`);
	});

	test('Should perform bulk actions - execute scenario on 1 ticket', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		this.server.loadFixtures('scenario_automations');
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.openExecuteScenario();
		assert.ok(TicketsList.bulkActions.executeScenarioModalExists);
		await TicketsList.bulkActions.executeScenario.objectAt(0).execute();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - execute scenario on 2 tickets', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		this.server.loadFixtures('scenario_automations');
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openExecuteScenario();
		assert.ok(TicketsList.bulkActions.executeScenarioModalExists);
		await TicketsList.bulkActions.executeScenario.objectAt(0).execute();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - merge 1 tickets', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openMergeEntities();
		assert.ok(TicketsList.bulkActions.mergeEntitiesModalExists);
		await TicketsList.bulkActions.checkIfMergePossible();
		await TicketsList.bulkActions.mergeEntities();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - merge 2 tickets', async function (assert) {
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.entityRow.objectAt(2).select();
		await TicketsList.bulkActions.openMergeEntities();
		assert.ok(TicketsList.bulkActions.mergeEntitiesModalExists);
		await TicketsList.bulkActions.checkIfMergePossible();
		await TicketsList.bulkActions.mergeEntities();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - assign 1 ticket', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.openAssignTo();
		await TicketsList.bulkActions.groupsTab.objectAt(0).selectGroup();
		await TicketsList.bulkActions.agentsTab.objectAt(0).selectAgent();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - assign 2 ticket', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.openAssignTo();
		await TicketsList.bulkActions.groupsTab.objectAt(0).selectGroup();
		await TicketsList.bulkActions.agentsTab.objectAt(0).selectAgent();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - pick up 1 ticket', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - pick up all ticket', async function (assert) {
		this.server.createList('ticket', 10, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.selectAll();
		await TicketsList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - pick up 2 ticket', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPage();
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
	 await TicketsList.bulkActions.pickEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - unwatch 1 ticket', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPageWithFilter({ view_id: 'monitored_by' });
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - unwatch 2 ticket', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.visitPageWithFilter({ view_id: 'monitored_by' });
		await TicketsList.entityRow.objectAt(0).select();
		await TicketsList.entityRow.objectAt(1).select();
		await TicketsList.bulkActions.unwatchEntity();
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should perform bulk actions - close 1 ticket via keyboard', async function (assert) {
		let successToastrSpy = spyFlashMessage('success');
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await performKeyboardActionForKeys(['x', '~']);
		assert.ok(successToastrSpy.calledWithExactly(this.intl.t("fs.tickets.close_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })));
	});

	test('Should perform bulk actions - mark as spam 1 ticket via keyboard', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await performKeyboardActionForKeys(['x', '!']);
		assert.equal(document.querySelector('.alert-success').innerText, `${this.intl.t("fs.tickets.spam_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })}`);
	});

	test('Should perform bulk actions - delete 1 ticket via keyboard', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await performKeyboardActionForKeys(['x', '#']);
		assert.equal(
			document.querySelector('.alert-success').innerText.replace(/\s+/g, ' ').trim(),
			`${this.intl.t("fs.tickets.delete_success_message", { count: 1, module: this.intl.t('fs.modules.Ticket') })} ${this.intl.t('fs.common.undo')}`
		);
	});

	test('Should perform bulk actions - pick up 1 ticket via keyboard', async function (assert) {
		let successToastrSpy = spyFlashMessage('success');
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await performKeyboardActionForKeys(['x', '@']);
		assert.ok(successToastrSpy.calledOnce);
	});

	test('Should navigate to next page on pressing ArrowRight', async function (assert) {
		this.server.createList('ticket', 31, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('Alt+ArrowRight');
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	test('Should navigate to next page when selecting page no', async function (assert) {
		this.server.createList('ticket', 31, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await TicketsList.paginationButtons.objectAt(1).select();
		await settled();
		assert.equal(document.querySelectorAll('.et-tr').length, 2);
	});

	test('Should navigate to details page when adding reply', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('x');
		await triggerKeyDown('r');
		assert.ok(TicketsList.navigatedToDetailsPage);
	});

	test('Should navigate to details page when adding forward reply', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('x');
		await triggerKeyDown('f');
		assert.ok(TicketsList.navigatedToDetailsPage);
	});

	test('Should navigate to details page to add note', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('x');
		await triggerKeyDown('n');
		assert.ok(TicketsList.navigatedToDetailsPage);
	});

	test('Should navigate to details page to add task', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('x');
		await triggerKeyDown('t');
		assert.ok(TicketsList.navigatedToDetailsPage);
	});

	test('Should navigate to details page on enter', async function (assert) {
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown('x');
		await triggerKeyDown('Enter');
		assert.ok(TicketsList.navigatedToDetailsPage);
	});

	test('Should show hover card for a row', async function (assert) {
		this.server.createList('ticket', 2, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();
		await triggerKeyDown(' ');
		await settled();
		await waitFor('.subject-card-description');
		assert.ok(TableCells.subjectCard.contentExists);
		await triggerKeyDown('ArrowDown');
	});

	test('If search service is down, return 206 with search_error, redirect to default view, and use minimal params for pagination', async function (assert) {
		let failureToastrSpy = spyFlashMessage('danger');
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		
		this.server.createList('ticket', 31, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		let APIRequestCount = 0;
		let minimalParamsCalledForPagination = false;
		let workspaceIdIncluded = false;

		this.server.get('/api/_/tickets', (schema, request) => {
			APIRequestCount++;
			
			const isCountCall = request.queryParams.only === 'count';
			if (isCountCall) {
				return new Response(200, {}, {
					tickets: [],
					meta: {
						count: 31
					}
				});
			}

			// Check if minimal params (for pagination in fallback)
			const isMinimalParams = request.queryParams.filter === 'new_and_my_open' && 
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
					tickets: schema.db.tickets.slice(30, 31),
					meta: {
						has_next: true,
						search_error: true
					}
				});
			}

			// First call: return 206 with search_error
			if (APIRequestCount === 1) {
				return new Response(206, {}, {
					tickets: schema.db.tickets.slice(0, 30),
					meta: {
						has_next: true,
						count: 31,
						search_error: true
					}
				});
			}

			return {
				tickets: schema.db.tickets,
				meta: {
					has_next: false,
				}
			};
		});

		// 1. Visit page and verify 206 response handling
		await TicketsList.visitPageWithFilter({ view_id: 'all_tickets' });
		assert.ok(failureToastrSpy.calledOnce, 'Failure toastr message is displayed when search service is down');
		assert.equal(currentURL(), '/tickets/view/new_and_my_open', 'Navigated to default view after search service down');

		// 2. Navigate to page 2 and verify minimal params are used
		await TicketsList.clickPaginateNext();
		assert.ok(minimalParamsCalledForPagination, 'Minimal params are used for pagination in fallback mode');
		assert.ok(workspaceIdIncluded, 'workspace_id is included in minimal params for multi-workspace mode');
		assert.equal(APIRequestCount, 4, 'Four API calls were made - search down, count, pagination, pagination count');

		// 3. Switch to another view to verify fallbackDbModel is cleared
		await TicketsList.viewList.clickTrigger();
		await TicketsList.viewList.default.clickAllTickets();
		assert.equal(currentURL(), '/tickets/view/all_tickets', 'Successfully navigated to all tickets view, fallbackDb cleared');
	});

	test('Page should display a generic error message for unhandled errors', async function(assert) {
		this.server.get('/api/_/tickets', () => {
			return { errors: [{ field: 'unknown', code: 'unknown_error' }] };
		}, 500);

		let dangerToastrSpy = spyFlashMessage('danger');
		await TicketsList.visitPage();
		assert.ok(dangerToastrSpy.calledOnce, 'Generic error toastr message is displayed');
	});

	test('Should be able to reorder table columns', async function (assert) {
		this.server.createList('ticket', 5, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		await TicketsList.visitPage();

		let prevColText;
		let finalText;
		let dragHandle = find('.drag_handle_header');

		prevColText = document.querySelector('.drag_handle_header').previousElementSibling.innerText;

		await triggerEvent(dragHandle, 'mousedown');
		await settled();
		await triggerEvent(dragHandle, 'mousemove');
		await settled();
		await triggerEvent(dragHandle, 'mousemove');
		await settled();
		await triggerEvent(dragHandle, 'mouseup');
		await settled();

		finalText = document.querySelector('.drag_handle_header').previousElementSibling.innerText;

		assert.notEqual(prevColText, finalText);
	});

	// Empty States - 1
	test('Should show new empty states when conditions are met - Without email config card and support portal card', async function (assert) {
		/**
			* Conditions for loading Empty State
			* User belongs to NA region
			* User has manage access for the module
			* No data is present for the module
			* Trial account
			* Single Workspace mode
			*/

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(EMPTY_STATE_ACCOUNT);
		await TicketsList.visitPage();

		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');
		assert.ok(EmptyState.cta.cardCTA[0].cardIconVisible, 'icon is visible');
		assert.equal(EmptyState.cta.cardCTA.length, 1, 'Email config card is not present as user doesnt have the required access');
		assert.equal(EmptyState.cta.cardCTA[0].cardTitleText, this.intl.t('fs.tickets.empty_state.cta.ticket_form.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[0].cardDescText, this.intl.t('fs.tickets.empty_state.cta.ticket_form.desc'), 'desc is as expected');

	})

	//Empty States - 2
	test('Should show new empty states when conditions are met - With email config and support portal card', async function (assert) {
		stubCurrentUser({
			...TEST_USER,
			privileges: [...TEST_USER.privileges, 'manage_email_settings', ],
			features: ["service_catalog"]
		});
		stubCurrentAccount({
			...EMPTY_STATE_ACCOUNT,
			msp: true,
			features: ["service_catalog"]
		});
		await TicketsList.visitPage();
		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');
		assert.equal(EmptyState.cta.cardCTA.length, 3, 'Email config card is  present as user has the required access');
		assert.equal(EmptyState.cta.cardCTA[0].cardTitleText, this.intl.t('fs.tickets.empty_state.cta.helpdesk_email.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[0].cardDescText, this.intl.t('fs.tickets.empty_state.cta.helpdesk_email.desc'), 'desc is as expected');
		assert.equal(EmptyState.cta.cardCTA[0].item.href, "/ws/1/admin/email_configs/new", 'url is as expected');
		assert.equal(EmptyState.cta.cardCTA[1].cardTitleText, this.intl.t('fs.tickets.empty_state.cta.support_portal.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[1].cardDescText, this.intl.t('fs.tickets.empty_state.cta.support_portal.desc'), 'desc is as expected');
		assert.equal(EmptyState.cta.cardCTA[2].cardTitleText, this.intl.t('fs.tickets.empty_state.cta.ticket_form.title'), 'title is as expected');
		assert.equal(EmptyState.cta.cardCTA[2].cardDescText, this.intl.t('fs.tickets.empty_state.cta.ticket_form.desc'), 'desc is as expected');
	});

	test('Should show new empty states when conditions are met - with MSP account as true', async function (assert) {
		stubCurrentUser({
			...TEST_USER,
			privileges: [...TEST_USER.privileges, 'manage_email_settings', ],
			features: ["service_catalog"]
		});
		stubCurrentAccount({
			...EMPTY_STATE_ACCOUNT,
			msp: false,
			features: ["service_catalog"]
		});
		await TicketsList.visitPage();
		assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');
		assert.ok(EmptyState.cta.cardCTA[0].item.href.includes("ws/2"), 'URL contains primary workspace id as expected');
	});

		//Empty States - on sample data load
		test('Should show new empty states when conditions are met - On sample data load', async function (assert) {
			stubCurrentUser({
				...TEST_USER,
				privileges: [...TEST_USER.privileges, 'manage_email_settings']
			});
			stubCurrentAccount({
				...EMPTY_STATE_ACCOUNT,
				features: ["service_catalog"]
			});
			this.emptyStateService = this.owner.lookup('service:empty-state');
			const mockResponseLoadSampleDataSuccess = {
				failed_modules: [],
				success_modules: ['tickets']
			}
			this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

			await TicketsList.visitPage();

			assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');

			await EmptyState.clickLoadSampleData();
			await waitUntil(() => TicketsList.emptyStateExists, { timeout: 8000 })
		assert.ok(TicketsList.emptyStateExists, 'Retry fetch called 4 times and then loaded empty state');
		});

	test('If move workspace bulk action is handled in BG', async function (assert) {
		this.server.loadFixtures('workspaces');
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		await prepareEntityData.call(this);

		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			workspaceOrderedIds: sortedIds,
			showRecommendedFeatures: true,
			subscription: {
				account_in_trail: true,
			}
		});
		stubCurrentUser(ESM_TEST_USER);
		await this.store.findAll('workspace');

		this.server.createList('ticket', 2, { status: 2, source: 2, priority: 2 });
		await TicketsList.visitPageWithFilter({ view_id: 'all_tickets' });

		let successToastrSpy = spyFlashMessage('success');
		await TicketsList.selectAll();
		await TicketsList.viewList.clickMoveWorkspace();

		// Selectors for AlterWorkspace component
		const workspaceFieldName = camelize(MOVE_FORM_PREFIX + 'workspace_id');
		const workspaceSelector = `[formserv-field-name="${workspaceFieldName}"] .ember-basic-dropdown-trigger`;
		await click(workspaceSelector);
		await click('.ember-power-select-option:nth-child(1)'); 
		await click('#move-form-submit > button');

		assert.ok(successToastrSpy.calledWithMatch('fs.tickets.move_ticket.success_msg_shortly'), 'Tickets will be moved shortly toaster is shown as expected');

		this.server.put('api/_/tickets/move_workspace', (schema, request) => {
			const req = JSON.parse(request.requestBody);
			const ids = req.ids.split(',');
			let failedIds = [];
			ids?.forEach(id => {
				failedIds.push(id);
			});
			return {
				failed_items: failedIds
			}
		});

		await TicketsList.selectAll();
		await TicketsList.viewList.clickMoveWorkspace();

		await click(workspaceSelector);
		await click('.ember-power-select-option:nth-child(2)'); 
		await click('#move-form-submit > button');

		assert.ok(successToastrSpy.calledWithMatch('fs.tickets.move_ticket.partial_success_msg'), 'Partial success toaster is shown as expected');
	});

	test('Should show banner when there are 10K plus tickets and in last page', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);
		this.server.get('/api/_/tickets', (schema) => {
			return {
				'tickets': schema.db.tickets,
				'meta': { 'offset': 0, 'has_next': false, 'count': 10001 }
			}
		});

		this.server.createList('ticket', 29, { status: 2, priority: 2 });
		await TicketsList.visitPage();

		assert.dom('.page-info-icon').exists('Page info icon is present');
		assert.dom('.alert-content').doesNotExist('Banner will present only in last page');

		const lastPage = 11;
		await TicketsList.paginationButtons.objectAt(lastPage).select();
		await settled();

		assert.dom('.alert-content').hasText(this.intl.t('fs.errors.ticket_page_limit_exceeded'), 'Banner should be displayed when in last page and has more than 10k tickets');
	});

	test('Should show page limit exceeded flash message when tickets api failed with error code page_limit_exceeded and should redirect to last page when page is not first page', async function (assert) {
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubCurrentUser(ESM_TEST_USER);

		this.server.createList('ticket', 29, { status: 2, priority: 2 });

		this.server.get('/api/_/tickets', (schema, request) => {
			if (request?.queryParams?.page === '2') {
				return new Response(400, {}, { errors: [{ field: 'search_service', code: 'page_limit_exceeded' }] });
			}

			return {
				tickets: schema.db.tickets,
				meta: { 'offset': 0, 'has_next': false, "count": 29 }
			}
		});

		const allTicketsViewData = {
			'ticketsListSelectedView': JSON.stringify({ view: 'all_tickets' }),
			'ticketsListPageParams::1::1': JSON.stringify({ page: 2 })
		};
		window.sessionStorage.setItem('storage:sessions/tickets', JSON.stringify(allTicketsViewData));

		let failureToastrSpy = spyFlashMessage('danger');

		await TicketsList.visitPage();

		assert.ok(failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.ticket_page_limit_exceeded')), 'Page Limit Exceeded flash message is shown');


		const { page } = urlSearchData(currentURL().replace(TicketsList.urls.all, ''));
		const perPage = 30;
		const lastPage = Math.ceil(10000 / perPage);

		assert.equal(page, lastPage, 'Redirected to last page');
	});
	
	// export_tickets privilege
	test('Should render export btn', async function (assert) {
		stubCurrentUser(ESM_TEST_USER); // no priv
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		prepareMockData(this);
		await TicketsList.visitPage();
		await TicketsList.clickApplyFilterBtn();
		assert.ok(TicketsList.isExportTicketsBtnVisible, 'Export button is hidden as expected, since the user has no privilege');
	});

	test('Should render export btn', async function (assert) {
		stubCurrentUser({ 
			...ESM_TEST_USER, 
			privileges: [ ...ESM_TEST_USER.privileges, 'export_tickets'], 
			userData: { ...ESM_TEST_USER.userData, privileged_workspaces: {...ESM_TEST_USER.userData.privileged_workspaces, export_tickets: [8, 11, 9, 12, 23]}} 
		});
		prepareMockData(this);
		await TicketsList.visitPage();
		await TicketsList.clickApplyFilterBtn();
		assert.ok(TicketsList.isExportTicketsBtnVisible, 'Export button is visible as expected, since the user has privilege');
	});

	test('Should render export btn with global workspace', async function (assert) {
		stubCurrentUser({ 
			...ESM_TEST_USER, 
			privileges: [ ...ESM_TEST_USER.privileges, 'export_tickets'], 
			userData: { ...ESM_TEST_USER.userData, privileged_workspaces: {...ESM_TEST_USER.userData.privileged_workspaces, export_tickets: [1]}} 
		});
		prepareMockData(this);
		await TicketsList.visitPage();
		await TicketsList.clickApplyFilterBtn();
		assert.ok(TicketsList.isExportTicketsBtnVisible, 'Export button is visible as expected, since the workspace is global');
	});

	test('Should not render export btn with unprivileged workspace', async function (assert) {
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, isMultiWorkspaceMode: true, currentWorkspaceId: 8});
		stubCurrentUser({ 
			...ESM_TEST_USER,
			userData: { ...ESM_TEST_USER.userData, privileged_workspaces: {...ESM_TEST_USER.userData.privileged_workspaces, export_tickets: [11]}} 
		});
		prepareMockData(this);
		await TicketsList.visitPage();
		await FormFields.selectSingleByText('workspace_id', 'HR');
		await TicketsList.clickApplyFilterBtn();
		assert.notOk(TicketsList.isExportTicketsBtnVisible, 'Export button is not visible as expected, since the workspace is different');
	});
});
