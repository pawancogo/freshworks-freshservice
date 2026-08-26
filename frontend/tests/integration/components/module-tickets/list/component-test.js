import { A } from '@ember/array';
import sinon from 'sinon';
import window from 'ember-window-mock';
import Response from "ember-cli-mirage/response";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setProperties } from '@ember/object';

import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent, click, waitUntil, settled, findAll } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupIntl } from 'ember-intl/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { jsonStringify  } from 'freshservice/utils/common';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase'

import resetStorages from 'ember-local-storage/test-support/reset-storage';
import ticketTableHeadersFixtures from 'freshservice/mirage/fixtures/ticket-table-headers';
import ticketAssociationFields from 'freshservice/mirage/fixtures/ticket-association-fields';

const XLA_SCORE_TICKET_TABLE_HEADER = {
	name: 'xla_score',
	position: 11,
	nested: null,
	selected: true,
	fixed: null,
	field_type: null,
	date_only: null,
	is_sortable: true,
	sort_key: 'xla_score',
	frozen: false,
	label: 'Experience Score',
	include: null,
	default: true,
	key: 'xla_score',
	id: 'xla_score'
};

import DOM from 'freshservice/tests/pages/components/module-tickets/list';
import TicketsList from 'freshservice/tests/pages/components/module-tickets/list';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import ViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/view-query-form';
import AdvancedViewQueryForm from 'freshservice/tests/pages/components/ui-components/common-module/advanced-view-query-form';
import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { workspaceField } from 'freshservice/mirage/fixtures/ticket-form-fields';

const TEST_USER = {
	isAdmin: true,
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: ['edit_ticket_properties', 'merge_or_split_ticket', 'reply_ticket', 'delete_ticket', 'view_contacts', 'export_tickets'],
};

const TEST_USER_NO_EDIT_PRIV = {
	preferences: { ticket_ui_preference: 'table' },
	scopes: ['all_tickets'],
	privileges: []
};

const TEST_ACCOUNT = {
	customTranslations: {
		module_names: {
			ticket: "ticket",
			tickets: "tickets",
			Ticket: "Ticket",
			Tickets: "Tickets"
		}
	}
};

const TEST_ACCOUNT_WITH_SKILL_ENABLED = {
	...TEST_ACCOUNT,
	isAgentSkillDataConfigured: true,
	temp_features: ['itsm_irp_agent_skills']
};

const ESM_TEST_USER = {
  preferences: { ticket_ui_preference: 'table' },
  scopes: ['all_tickets'],
  privileges: ['manage_tickets'],
  userData: {
    privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
  }
}

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	advanced_query_hash: undefined,
	view: 'new_and_my_open',
};

const DEFAULT_STATE_EMPTY_RESPONSE = {
	"tickets": [],
	"meta": { "offset": 0, "has_next": false, "editable_ids": [] }
};

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

async function renderComponent(){
	await render(hbs`<ModuleTickets::List
			@modelParams				  = {{this.model.params}}
			@modelView 						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);
}

async function applyFilters(mockData, assert) {
  if (mockData.rangeFields) {
    for (let i = 0; i < mockData.rangeFields.length; i++) {
      let [name, value] = mockData.rangeFields[i];
      await FormFields.selectSingleByText(name, value);
      await ViewQueryForm.dateRange.open();
      await ViewQueryForm.dateRange.select();
      assert.equal(FormFields.getPSDropdownSelectedTextByName(name), value);
    }
  }

  for (let i = 0; i < mockData.dropdowns.length; i++) {
    let [name, value, isMulti, search] = mockData.dropdowns[i];
    if (isMulti) {
      if (search) {
        for (let j = 0; j < value.length; j++) {
          await FormFields.autocompleteSelectMultipleByText(name, value[j]);
        }
      } else {
        for (let j = 0; j < value.length; j++) {
          await FormFields.selectSingleByText(name, value[j]);
        }
      }
      assert.equal(
        FormFields.getPSMultiSelectTextsByName(name),
        value.join(',')
      );
    } else {
      await FormFields.selectSingleByText(name, value);
      assert.equal(FormFields.getPSDropdownSelectedTextByName(name), value);
    }
  }

  let input = await FormFields.clickCheckbox('priority', 'High');
  assert.ok(FormFields.isCheckBoxChecked(input));
  await ViewQueryForm.applyFilter();
}

async function testFilters(assert, msp) {
	assert.expect(2);
	this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

	let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
	TEST_ESM_ACC.msp = msp;
	stubCurrentAccount({...TEST_ESM_ACC, features: ['status_page']});
	stubCurrentUser(ESM_TEST_USER);
	await this.store.findAll('workspace');

	this.setProperties({
		model: {
			view: await this.store.findRecord('ticket-filter', 9),
			params: DEFAULT_PARAMS
		},
		updateIndexPage: sinon.stub(),
		resetViewQueryParams: sinon.stub()
	});

	await renderComponent();

	let MOCK_DATA = {
		dropdowns: [
			['status_page_incident_id', this.intl.t('fs.common.published')]
		]
	};
	await applyFilters(MOCK_DATA, assert);
}


/**
 * ======================================	*
 *						CURRENT COVERAGE 						*
 * --------------------------------------	*
 *			Statements : 39.02% (128/328)			*
 *			Branches   : 23.76% (48/202)			*
 *			Functions  : 43.24% (48/111)			*
 *			Lines      : 38.94% (125/321)			*
 * ======================================	*
 */

module('Integration | Component | module-tickets/list/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupIntl(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		setupKbase((k) => k, (k) => k);
		this.store = this.owner.lookup('service:store');

		this.owner.setupRouter();
		this.owner.lookup('service:moment').setLocale('en');

		// Prepare data for the page
		this.server.loadFixtures('ticket-filters');
		this.server.loadFixtures('ticket-form-fields');
		this.server.loadFixtures('ticket-table-headers');

		window.WorkspaceStrategiesUtils = {
			...(window.WorkspaceStrategiesUtils || {}),
			getMultiSelectWorkspaceInputType: () => 'auto-complete',
			getsearchVisiblityStrategy: () => 3,
			getClientIdFromStrategy: ({ clientId }) => clientId,
			getWorkspacesOfField: () => [],
			canRemoveWorkspace: () => false,
			getWorkspaceUrlConfig: () => ({ shouldAddWorkspaceParams: false, paramName: 'workspace_ids' })
		};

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

	// 2.
	test('Empty state check & in default filter view', async function (assert) {
		const stub = sinon.stub();
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: [] });
		const expectedEmptyState = {
			text: this.intl.t('fs.tickets.default.all_tickets_empty_msg'),
			linkText: this.intl.t('fs.common.new_ticket'),
			link: '/a/tickets/new'
		};
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.server.get('/api/_/tickets', DEFAULT_STATE_EMPTY_RESPONSE); // Default state, empty response
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(DOM.emptyState.text, expectedEmptyState.text, `Empty state text '(${expectedEmptyState.text})' appears as expected`);
		assert.equal(DOM.emptyState.linkText, expectedEmptyState.linkText, `Empty state link text '(${expectedEmptyState.linkText})' appears as expected`);
		assert.ok(DOM.emptyState.link.includes(expectedEmptyState.link), `Empty state link url points to Ember New Ticket Page - '${expectedEmptyState.link}' as expected`);
	});

	// 3.
	test('Empty state check in custom filter', async function (assert) {
		assert.expect(6);
		this.server.get('/api/_/tickets', DEFAULT_STATE_EMPTY_RESPONSE); // Default state, empty response

		const stub = sinon.stub();
		const expected = {
			text: this.intl.t('fs.tickets.default.no_tickets_in_view'),
			links: [
				{ url: '/a/tickets/view/new_and_my_open', linkText: this.intl.t('fs.common.new_open_tickets') },
				{ url: '/a/tickets/view/all_tickets', linkText: this.intl.t('fs.common.all_tickets') }
			]
		};
		const customFilterView = await this.store.findRecord('ticket-filter', '2'); // Custom filter view
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.ok(DOM.filterToggleExists, 'Custom Filter: Filter toggle button exists as expected');
		assert.equal(DOM.emptyState.text, expected.text, `Custom Filter:  Empty state text '(${expected.text})' appears as expected`);
		DOM.emptyState.links.forEach((link, i) => {
			assert.ok(link.url.includes(expected.links[i].url), `Custom Filter:  Empty state url ${i+1} is '${expected.links[i].url}' as expected`);
			assert.equal(link.linkText, expected.links[i].linkText, `Custom Filter:  Empty state link text ${i+1} is '${expected.links[i].linkText}' as expected`);
		});
	});

	// 4.
	test('Empty state check in spam/trash filter', async function (assert) {
		assert.expect(6);
		this.server.get('/api/_/tickets', DEFAULT_STATE_EMPTY_RESPONSE); // Default state, empty response

		const stub = sinon.stub();
		const expected = {
			text: this.intl.t('fs.tickets.default.no_tickets_in_view'),
			links: [
				{ url: '/a/tickets/view/new_and_my_open', linkText: this.intl.t('fs.common.new_open_tickets') },
				{ url: '/a/tickets/view/all_tickets', linkText: this.intl.t('fs.common.all_tickets') }
			]
		};
		const spamFilterView = await this.store.findRecord('ticket-filter', 'spam'); // Spam filter view
		this.setProperties({
			model: { view: spamFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.notOk(DOM.filterToggleExists, 'Spam Filter: Filter toggle button does not exist for spam/delete filter as expected');
		assert.equal(DOM.emptyState.text, expected.text, `Spam Filter: Empty state text '(${expected.text})' appears as expected`);
		DOM.emptyState.links.forEach((link, i) => {
			assert.ok(link.url.includes(expected.links[i].url), `Spam Filter: Empty state url ${i+1} is '${expected.links[i].url}' as expected`);
			assert.equal(link.linkText, expected.links[i].linkText, ` Spam Filter:Empty state link text ${i+1} is '${expected.links[i].linkText}' as expected`);
		});
	});

	// FS-326839 — CSV High: UI "Ticket listview bulk update department toaster" (list → bulk update entry point)
	test('[FS-326839] Ticket listview: selecting tickets opens bulk update modal', async function (assert) {
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		await DOM.entityRow.objectAt(0).select();
		await DOM.entityRow.objectAt(1).select();
		await DOM.bulkActions.openBulkUpdate();
		await settled();

		assert.ok(
			DOM.bulkActions.bulkActionsModalExists,
			'Bulk update modal opens from ticket list for multi-select (MSP bulk update toaster scenarios use this path)'
		);
	});

	// 5.
	test('Table should not have checkbox columns without edit priv', async function (assert) {
		// Arrange
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		const expectedTicketsCount = 15;
		let expectedColumnsCount = A(ticketTableHeadersFixtures).filterBy('selected', true).length;
		expectedColumnsCount = expectedColumnsCount
			- 1  /* -- no separate display id col -- */
			+ 1  /* -- drag handle col  -- */
			+ 0; /* -- checkbox column NOT  included since the test-user has no edit priv -- */
		stubCurrentUser(TEST_USER_NO_EDIT_PRIV);
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		// Assert
		let numFrozenCols = DOM.tableHeaderCols.filterBy('frozen').length;
		assert.ok(DOM.tableExists, 'Tickets table exists as expected');
		assert.ok(DOM.tableOptionsExists, 'Table options exists as expected');
		assert.equal(DOM.currentViewName, this.intl.t('fs.common.module_views.default_views.new_and_my_open', { "module" : this.intl.t('fs.modules.Tickets')}), `Current view name is 'New & My Open Tickets' as expected`);
		assert.equal(DOM.numTableRows, expectedTicketsCount, 'Expected tickets in the table = 11');
		assert.equal(DOM.numTableCols, expectedColumnsCount, 'Expected columns in the table = 9 (without checkbox column)');
		assert.equal(numFrozenCols, 2, 'Expected frozen column count = 2 (no checkbox col + requester col + drag handle col)');
		assert.ok(DOM.allFilterRows.length, 'Filter section exists as expected');

		assert.equal(DOM.numStatusDropdowns, 0, 'Status cells are not of type dropdown as expected');
		assert.equal(DOM.numStatusReadOnlyTexts, expectedTicketsCount, 'Status cells are of type read-only text, with expected count=11');

		assert.equal(DOM.numPriorityDropdowns, 0, 'Priority cells are not of type dropdown as expected');
		assert.equal(DOM.numPriorityReadOnlyTexts, expectedTicketsCount, 'Priority cells are of type read-only text, with expected count=11');

		assert.equal(DOM.numAssignToDropdowns, 0, 'Assigned-to cells are not of type dropdown as expected');
		assert.equal(DOM.numAssignToReadOnlyTexts, expectedTicketsCount, 'Assigned-to cells are of type read-only text, with expected count=11');
	});

	// 6.
	test('Page render basic checks', async function (assert) {
		// Arrange
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		const expectedTicketsCount = 15;
		let expectedColumnsCount = A(ticketTableHeadersFixtures).filterBy('selected', true).length;
		expectedColumnsCount = expectedColumnsCount
			- 1  /* -- no separate display id col -- */
			+ 1  /* -- drag handle col  -- */
			+ 1; /* -- checkbox column  included since the test-user has edit priv -- */
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		// Assert
		let numFrozenCols = DOM.tableHeaderCols.filterBy('frozen').length;
		assert.ok(DOM.tableExists, 'Tickets table exists as expected');
		assert.ok(DOM.tableOptionsExists, 'Table options exists as expected');
		assert.equal(DOM.currentViewName, this.intl.t('fs.common.module_views.default_views.new_and_my_open', { "module" : this.intl.t('fs.modules.Tickets')}), `Current view name is 'New & My Open Tickets' as expected`);
		assert.equal(DOM.numTableRows, expectedTicketsCount, 'Expected tickets in the table = 11');
		assert.equal(DOM.numTableCols, expectedColumnsCount, 'Expected columns in the table = 10 (including checkbox column)');
		assert.equal(numFrozenCols, 3, 'Expected frozen column count = 3 (checkbox col + requester col + drag handle col)');
		assert.ok(DOM.allFilterRows.length, 'Filter section exists as expected');

		assert.equal(DOM.numStatusDropdowns, expectedTicketsCount, 'Status cells are of dropdown type, with expected count=11');
		assert.equal(DOM.numPriorityDropdowns, expectedTicketsCount, 'Priority cells are of dropdown type, with expected count=11');
		assert.equal(DOM.numAssignToDropdowns, expectedTicketsCount, 'Assigned-to cells are of dropdown type, with expected count=11');
	});

	test('[test-id: 61813290, 61813293, 61813297] - Verify Experience score column displays correctly in ticket list view with valid  and empty xla score ', async function (assert) {
		assert.expect(5);

		this.server.get('/api/_/tickets/headers', () => ({
			headers: [...ticketTableHeadersFixtures, XLA_SCORE_TICKET_TABLE_HEADER],
		}));

		this.server.create('ticket', {
		  type: 'Incident',
		  status: 2,
		  source: 2,
		  priority: 2,
		  xla: { score: 91, score_level: 'excellent' },
		}, 'withResponder', 'withRequester');

		this.server.create('ticket', {
		  type: 'Incident',
		  status: 2,
		  source: 2,
		  priority: 2,
		  xla: null,
		}, 'withResponder', 'withRequester');

		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub,
		});

		await renderComponent();

		assert.ok(TicketsList.xlaScoreHeaderExists, 'Experience Score column header th is present');
		assert.equal(
			TicketsList.xlaScoreHeaderLabelText,
			'Experience Score',
			'Header label shows Experience Score as expected'
		);
		assert.equal(
			TicketsList.numXlaScoreSuccessBadges,
			1,
			'EXCELLENT level uses success badge for first ticket as expected'
		);
		assert.ok(
			TicketsList.xlaScoreCells[0].rowText.includes('91'),
			'Xla score of 91 is shown for first ticket as expected'
		);
		assert.ok(
			TicketsList.xlaScoreCells[1].rowText.includes('-'),
			'Empty xla score shown as - for second ticket as expected'
		);
	});

	test('[test-id: 61813301] - Verify Experience Score columns are sortable in ascending and descending order', async function (assert) {
		assert.expect(2);

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_ticket_xla_policy'] });

		this.server.get('/api/_/tickets/headers', () => ({
			headers: [...ticketTableHeadersFixtures, XLA_SCORE_TICKET_TABLE_HEADER],
		}));

		this.server.create(
			'ticket',
			{
				type: 'Incident',
				status: 2,
				source: 2,
				priority: 2,
				xla: { score: 50, score_level: 'GOOD' },
			},
			'withResponder',
			'withRequester'
		);

		const sortCallbackSpy = sinon.spy();
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: sortCallbackSpy,
			resetViewQueryParams: stub,
		});

		await renderComponent();
		await settled();
		sortCallbackSpy.resetHistory();

		await TicketsList.xlaScoreSort();
		assert.ok(
			sortCallbackSpy.calledWithMatch({ order_by: 'xla_score', order_type: 'desc', page: 1 }),
			'Sorting tickets by Experience Score column in descending order'
		);

		await TicketsList.xlaScoreSort();
		assert.ok(
			sortCallbackSpy.calledWithMatch({ order_by: 'xla_score', order_type: 'asc', page: 1 }),
			'Sorting tickets by Experience Score column in ascending order'
		);
	});

	test('[test-id: 61814566, 61814567, 61813289] - Verify basic filter for tickets by Experience score level using Excellent and Good level', async function (assert) {
		assert.expect(6);

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_ticket_xla_policy'] });

		const updateIndexPageSpy = sinon.spy();
		const resetStub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: updateIndexPageSpy,
			resetViewQueryParams: resetStub,
		});

		await renderComponent();
		await settled();
		updateIndexPageSpy.resetHistory();

		const excellentLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.excellent');
		const goodLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.good');
		const excellentCheckbox = await FormFields.clickCheckbox('xla_score_level', excellentLabel);
		const goodCheckbox = await FormFields.clickCheckbox('xla_score_level', goodLabel);
		assert.ok(FormFields.isCheckBoxChecked(excellentCheckbox), 'Excellent is checked under Experience score level');
		assert.ok(FormFields.isCheckBoxChecked(goodCheckbox), 'Good is checked under Experience score level');

		await ViewQueryForm.applyFilter();
		await settled();

		assert.ok(updateIndexPageSpy.called, 'Apply filters triggers updateIndexPage');

		const transitionParams = updateIndexPageSpy.lastCall.args[0];
		assert.ok(transitionParams.query_hash, 'Transition params include query_hash');

		const queryHash = JSON.parse(transitionParams.query_hash);
		const xlaLevelCondition = queryHash.find((q) => q.condition === 'xla_score_level');
		assert.ok(xlaLevelCondition, 'query_hash includes xla_score_level');
		assert.deepEqual(
			xlaLevelCondition.value,
			['excellent', 'good'],
			'Excellent and Good map to excellent and good in query_hash'
		);
	});

	test('[test-id: 61814572, 61814573, 61813288] - Verify advanced filtering of tickets by Experience score level using Average and Poor levels', async function (assert) {
		assert.expect(6);

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_ticket_xla_policy'] });

		this.server.createList(
			'ticket',
			3,
			{ type: 'Incident', status: 2, source: 2, priority: 2 },
			'withResponder',
			'withRequester'
		);

		const updateIndexPageSpy = sinon.spy();
		const resetStub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: updateIndexPageSpy,
			resetViewQueryParams: resetStub,
		});

		await renderComponent();
		await settled();

		await TicketsList.clickAdvancedFilterBtn();

		await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(0).addField.click();
		await settled();

		const ticketSection = AdvancedViewQueryForm.advancedQueryFormSection.ticketFilterSection;
		const lastRowIndex = ticketSection.filterRows.length - 1;
		assert.ok(lastRowIndex >= 0, 'ticket advanced filter has a filter row');
		await ticketSection.filterRows.objectAt(lastRowIndex).fieldKeyDropdown();

		const experienceScoreLevelLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.title');
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => experienceScoreLevelLabel && el.textContent.includes(experienceScoreLevelLabel)
			)
		);

		assert.ok(ticketSection.filterRows.length > 0, 'ticket filter row exists after field selection');
		const lastRowAfterField = ticketSection.filterRows.length - 1;
		await ticketSection.filterRows.objectAt(lastRowAfterField).conditionDropdown();

		const includesLabel = this.intl.t('fs.common.module_views.advanced_view_query.operators.includes');
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => includesLabel && el.textContent.includes(includesLabel)
			)
		);

		const averageLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.average');
		const poorLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.levels.poor');
		const xlaLevelPowerSelect = ticketSection.valueFieldPowerSelectSelector('xla_score_level');
		await clickTrigger(xlaLevelPowerSelect);
		await selectChoose(xlaLevelPowerSelect, averageLabel);
		await clickTrigger(xlaLevelPowerSelect);
		await selectChoose(xlaLevelPowerSelect, poorLabel);

		updateIndexPageSpy.resetHistory();

		await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
		await settled();

		assert.ok(updateIndexPageSpy.called, 'Apply advanced filter triggers updateIndexPage');

		const transitionParams = updateIndexPageSpy.lastCall.args[0];
		assert.ok(transitionParams.advanced_query_hash, 'Transition params include advanced_query_hash');

		const advancedHash = JSON.parse(transitionParams.advanced_query_hash);
		const xlaLevelCondition = advancedHash.all.find((q) => q.condition === 'xla_score_level');
		assert.ok(xlaLevelCondition, 'advanced_query_hash includes xla_score_level');
		assert.deepEqual(
			xlaLevelCondition.value,
			['average', 'poor'],
			'Average and Poor map to average and poor in advanced_query_hash'
		);
	});

	test('[test-id: 61814562, 61813286] - Verify advanced filtering of tickets by Experience score using "equals" operator returns exact matches', async function (assert) {
		assert.expect(8);

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_ticket_xla_policy'] });

		this.server.get('/api/_/tickets/headers', () => ({
			headers: [...ticketTableHeadersFixtures, XLA_SCORE_TICKET_TABLE_HEADER],
		}));

		const updateIndexPageSpy = sinon.spy();
		const resetStub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: updateIndexPageSpy,
			resetViewQueryParams: resetStub,
		});

		await renderComponent();
		await settled();

		await TicketsList.clickAdvancedFilterBtn();

		await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(0).addField.click();
		await settled();

		const ticketSection = AdvancedViewQueryForm.advancedQueryFormSection.ticketFilterSection;
		const lastRowIndex = ticketSection.filterRows.length - 1;
		assert.ok(lastRowIndex >= 0, 'ticket advanced filter has a filter row');
		await ticketSection.filterRows.objectAt(lastRowIndex).fieldKeyDropdown();

		const experienceScoreLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.title');
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => experienceScoreLabel && el.textContent.includes(experienceScoreLabel)
			)
		);

		assert.ok(ticketSection.filterRows.length > 0, 'ticket filter row exists after field selection');
		const lastRowAfterField = ticketSection.filterRows.length - 1;
		await ticketSection.filterRows.objectAt(lastRowAfterField).conditionDropdown();

		const equalsLabel = this.intl.t('fs.common.module_views.advanced_view_query.operators.equals');
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => equalsLabel && el.textContent.includes(equalsLabel)
			)
		);

		const exactScore = 75;
		await ticketSection.xlaScoreValueField.fillIn(String(exactScore));

		updateIndexPageSpy.resetHistory();

		await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
		await settled();

		assert.ok(updateIndexPageSpy.called, 'Apply advanced filter triggers updateIndexPage');

		const transitionParams = updateIndexPageSpy.lastCall.args[0];
		assert.ok(transitionParams.advanced_query_hash, 'Transition params include advanced_query_hash');

		const advancedHash = JSON.parse(transitionParams.advanced_query_hash);
		const xlaScoreCondition = advancedHash.all.find((q) => q.condition === 'xla_score');
		assert.ok(xlaScoreCondition, 'advanced_query_hash includes xla_score');
		assert.equal(xlaScoreCondition.operator, 'is', 'equals maps to operator is');
		assert.equal(xlaScoreCondition.type, 'default', 'xla_score advanced rule uses default field type');
		assert.strictEqual(
			Number(xlaScoreCondition.value),
			exactScore,
			'advanced_query_hash xla_score value is an exact match for the entered score'
		);
	});

	test('[test-id: 61814564] - Verify advanced filtering of tickets by Experience score using "greater than or equal to" operator returns matching and higher values', async function (assert) {
		assert.expect(8);

		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_ticket_xla_policy'] });

		this.server.get('/api/_/tickets/headers', () => ({
			headers: [...ticketTableHeadersFixtures, XLA_SCORE_TICKET_TABLE_HEADER],
		}));

		this.server.create(
			'ticket',
			{
				type: 'Incident',
				status: 2,
				source: 2,
				priority: 2,
				xla: { score: 88, score_level: 'excellent' },
			},
			'withResponder',
			'withRequester'
		);
		this.server.create(
			'ticket',
			{
				type: 'Incident',
				status: 2,
				source: 2,
				priority: 2,
				xla: { score: 35, score_level: 'POOR' },
			},
			'withResponder',
			'withRequester'
		);

		const updateIndexPageSpy = sinon.spy();
		const resetStub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: updateIndexPageSpy,
			resetViewQueryParams: resetStub,
		});

		await renderComponent();
		await settled();

		await TicketsList.clickAdvancedFilterBtn();

		await AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.objectAt(0).addField.click();
		await settled();

		const ticketSection = AdvancedViewQueryForm.advancedQueryFormSection.ticketFilterSection;
		const lastRowIndex = ticketSection.filterRows.length - 1;
		assert.ok(lastRowIndex >= 0, 'ticket advanced filter has a filter row');
		await ticketSection.filterRows.objectAt(lastRowIndex).fieldKeyDropdown();

		const experienceScoreLabel = this.intl.t('fs.common.export_fields.ticket_fields.xla_score.title');
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => experienceScoreLabel && el.textContent.includes(experienceScoreLabel)
			)
		);

		assert.ok(ticketSection.filterRows.length > 0, 'ticket filter row exists after field selection');
		const lastRowAfterField = ticketSection.filterRows.length - 1;
		await ticketSection.filterRows.objectAt(lastRowAfterField).conditionDropdown();

		const greaterOrEqualLabel = this.intl.t(
			'fs.common.module_views.advanced_view_query.operators.greater_than_or_equal'
		);
		await click(
			findAll(ticketSection.ruleFieldDropdownOptionSelector).find(
				(el) => greaterOrEqualLabel && el.textContent.includes(greaterOrEqualLabel)
			)
		);

		const thresholdScore = 60;
		await ticketSection.xlaScoreValueField.fillIn(String(thresholdScore));

		updateIndexPageSpy.resetHistory();

		await AdvancedViewQueryForm.formFooter.applyFilterBtn.click();
		await settled();

		assert.ok(updateIndexPageSpy.called, 'Apply advanced filter triggers updateIndexPage');

		const transitionParams = updateIndexPageSpy.lastCall.args[0];
		assert.ok(transitionParams.advanced_query_hash, 'Transition params include advanced_query_hash');

		const advancedHash = JSON.parse(transitionParams.advanced_query_hash);
		const xlaScoreCondition = advancedHash.all.find((q) => q.condition === 'xla_score');
		assert.ok(xlaScoreCondition, 'advanced_query_hash includes xla_score');
		assert.equal(
			xlaScoreCondition.operator,
			'is_greater_than_or_equal',
			'greater than or equal maps to is_greater_than_or_equal'
		);
		assert.equal(xlaScoreCondition.type, 'default', 'xla_score advanced rule uses default field type');
		assert.strictEqual(
			Number(xlaScoreCondition.value),
			thresholdScore,
			'advanced_query_hash xla_score value is the entered threshold for >= (matching and higher scores)'
		);
	});

	// 7.
	test('Table sort checks', async function (assert) {
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const sortCallbackSpy = sinon.spy();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: sortCallbackSpy,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		// Assert sort dropdown open + options check
		await DOM.clickSortDropdown();
		assert.deepEqual(
			DOM.sortOptions.default,
			['Status',
			'Priority',
			'Created Date',
			'Last Modified Date',
			'Due date',
			this.intl.t('fs.common.dir_asc'),
			this.intl.t('fs.common.dir_desc')],
			`Default sort options ('Due by time', 'Date created', 'Last modified', 'Priority', 'Status') and directions ('Asc', 'Desc') exist as expected`
		);
		assert.deepEqual(
			DOM.sortOptions.defaultSelected,
			['Created Date', this.intl.t('fs.common.dir_desc')],
			`Default selected sort options ('Date created' & 'Descending') exists as expected`
		);

		// Assert sort option click + param check
		await DOM.clickSortOption1();
		assert.ok(
			sortCallbackSpy.calledWithMatch({ order_by: 'status', order_type: 'desc', page: 1 }),
			`Sort action was triggered with expected params ('Status')`
		);

		// Assert sort direction click + param check
		await DOM.clickSortDropdown();
		await DOM.clickSortDirOptionAsc();
		assert.ok(
			sortCallbackSpy.calledWithMatch({ order_type: 'asc', page: 1 }),
			`Sort action was triggered with expected params ('Asc')`
		);
	});

	// 8.
	test('Table pagination checks', async function (assert) {

		// Create random ticket data with both requester and agent mapped to each
		this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		const stub = sinon.stub();
		const paginationCallbackSpy = sinon.spy();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: paginationCallbackSpy,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		// Assert
		assert.ok(DOM.paginatePrevBtnDisabled, 'Top pagination: Previous button is disabled as expected');
		assert.notOk(DOM.paginateNextBtnDisabled, 'Top pagination: Next button is enabled as expected');
		assert.equal(DOM.paginateText, this.intl.t('fs.common.paginate_x-y_of_z', {"end":"30","start":"1","total":"35"}), `Top pagination: '1 - 30 of 35' text exists as expected`);
		assert.ok(DOM.paginateBottomPrevBtnDisabled, 'Bottom pagination: Previous button is disabled as expected');
		assert.notOk(DOM.paginateBottomNextBtnDisabled, 'Bottom pagination: Next button is enabled as expected');
		assert.equal(DOM.paginateBottomActivePageNumber, 1, 'Current page is 1 as expected');

		await DOM.clickPaginateNext();

		assert.ok(
			paginationCallbackSpy.calledWithMatch({ page: 2 }),
			'Paginate next callback was triggered with expected params (page=2)'
		);
	});

	// TODO (sreeeram): analyse and fix the below test
	// 9. Apply filters
	skip('Should be able to apply filters', async function (assert) {
		this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		stubCurrentAccount({ ...TEST_ACCOUNT});

		this.setProperties({
			model: {
				view: await this.store.findRecord('ticket-filter', 'new_and_my_open'),
				params: DEFAULT_PARAMS
			},
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});

		await renderComponent();

		let MOCK_DATA = {
			rangeFields: [
				['created_at', this.intl.t('fs.common.date.time_period')],
				['cf_cust_date_only', this.intl.t('fs.common.date.time_period')],
			],
			dropdowns: [
				['category', 'Hardware'],
				['sub_category', 'Computer'],
				['item_category', 'Mac'],
				['cf_sec_3_dep_1_l1', 'category 1'],
				['cf_sec_3_dep_1_l2', 'subcategory 1'],
				['cf_sec_3_dep_1_l3', 'item 1'],
				['cf_cust_date_time', this.intl.t('fs.common.date.in_the_last')],
				// ['cf_sec_3_cb_1', this.intl.t('fs.common.date.selected')],
				['source', ['Email', 'Phone'], true],
				['cf_lf_department_custom_lookup', ['HR', 'IT'], true, true]
			]
		}
    await applyFilters(MOCK_DATA, assert);
	});

	skip('should be able to apply advanced filters', async function(assert) {
		this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		stubCurrentAccount({ ...TEST_ACCOUNT, isMultiWorkspaceMode: true, temp_features: ['msp_ws_multi_select']});
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 11, 9, 12, 23],
					edit_ticket_properties: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties', 'move_tickets']
		});
		await this.store.findAll('workspace')
		const view = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');
		const params = { ...DEFAULT_PARAMS, advanced_query_hash: view.advancedQueryHash };
		this.setProperties({
			model: {
				view,
				params
			},
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});
		await renderComponent();
		assert.equal(AdvancedViewQueryForm.multiSelectWorkspaceField.selectedOptions.length, 2, 'Expected 2 selected options');
	});

	test('should be able to apply filters on association fields of the module', async function(assert) {
		assert.expect(2);
    await testFilters.call(this, assert, false);
  });

  test('MSP_ENV: should be able to apply filters on association fields of the module with MSP', async function(assert) {
		assert.expect(2);
    await testFilters.call(this, assert, true);
  });

	test('Table should render in read only mode for archived view', async function (assert) {
		// Arrange
		this.server.createList('ticket', 1, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'asArchived', 'asReadOnly');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'archived_tickets');
		let expectedColumnsCount = A(ticketTableHeadersFixtures).filterBy('selected', true).length;
		const expectedFilterCount = 4; /* --Agent, group, created_at, priority -- */

		this.set('model', { view: defaultFilterView, params: DEFAULT_PARAMS });

		expectedColumnsCount = expectedColumnsCount
			- 1  /* -- no separate display id col -- */
			+ 1  /* -- drag handle col  -- */
			- 2  /* -- state column and custom fields not displayed for archived view  -- */
			+ 0; /* -- checkbox column NOT  included since the test-user has no edit priv -- */

		// Act
		await renderComponent();

		// Assert
		assert.equal(DOM.currentViewName, this.intl.t('fs.common.module_views.default_views.archived_tickets', {
			module: this.intl.t('fs.modules.Tickets')
		}), `Current view name is 'Archived' as expected`);
		assert.equal(DOM.allFilterRows.length, expectedFilterCount, 'Filter fields exist as expected');
		assert.equal(DOM.numTableCols, expectedColumnsCount, 'Expected columns in the table = 8');
		assert.notOk(DOM.paginateBottomVisible, 'Bottom pagination hidden');
		assert.notOk(DOM.selectRowExists, 'Row selectors hidden');
		assert.ok(DOM.archivalBannerVisible, 'Banner displayed for archival view');


		// disabling inline edits
		assert.equal(DOM.numStatusDropdowns, 0, 'Status cells are not of type dropdown as expected');
		assert.equal(DOM.numPriorityDropdowns, 0, 'Priority cells are not of type dropdown as expected');
		assert.equal(DOM.numAssignToDropdowns, 0, 'Assigned-to cells are not of type dropdown as expected');
	});

	test('Should check all fixed table cells along with status & priority dropdown in RTL mode & check for 500 errors', async function (assert) {
		let failureToasterSpy = spyFlashMessage('danger');

		stubCurrentUser({ ...TEST_USER, isRtl: true });

    this.server.loadFixtures('locations');
		this.server.put('/api/_/tickets/quick_action', async () => {
			return new Response(500, {}, {});
		});
		this.server.get('/api/_/tickets/headers', () => {
			let response = [];
			let frozen_columns = ['ticket_subject', 'assigned_to', 'requester', 'display_id'];

			ticketTableHeadersFixtures.forEach((header) => {
				let temp = { ...header };
				temp.frozen = frozen_columns.includes(header.name);
				temp.fixed = frozen_columns.includes(header.name);
				response.push(temp);
			});

			return { headers: response };
		});

		this.server.createList('ticket', 30, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		this.setProperties({
			model: {
				view: await this.store.findRecord('ticket-filter', 'new_and_my_open'),
				params: DEFAULT_PARAMS
			},
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});

		await renderComponent();

		// check if requester card exits
		await TableCells.requesterCard.open();
		await TableCells.requesterCard.openCard();
		assert.ok(TableCells.requesterCard.contentExists);
		await TableCells.requesterCard.closeCard();
		// check if subject card exits
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.ok(TableCells.subjectCard.contentExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');

		await click('.priority-list-trigger');
		await click('.priority-dropdown-content .priority-list > .priority-option:nth-child(3)');

		await click('.status-list-trigger');
		await click('.status-dropdown-content .status-list > .status-option:nth-child(2)');

		assert.ok(failureToasterSpy.calledTwice);
	});


	skip('Table per page dropdown checks', async function (assert) {
        stubCurrentUser({
            ...TEST_USER,
            userData: {
                preferences: {
                    per_page_count: 30
                },
            }
        });
        stubCurrentAccount(TEST_ACCOUNT);
        this.set('currentUser', this.owner.lookup('service:current-user'));
        this.server.put('/api/_/agents/:id/entity-per-page', {}, 200);
        // Create random ticket data with both requester and agent mapped to each
        this.server.createList('ticket', 90, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
        const stub = sinon.stub();
        const paginationCallbackSpy = sinon.spy();
        const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		// changing `orderBy` and `order_by` params from model view and model params to avoid some certain conditions and make this scenario pass
		defaultFilterView.set('orderBy', undefined);
		this.setProperties({
            model: { view: defaultFilterView, params: { ...DEFAULT_PARAMS, order_by: undefined } },
            updateIndexPage: paginationCallbackSpy,
            resetViewQueryParams: stub
        });
        // Act
        await renderComponent();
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
    });

	/**
	 * TODOS:
	 * - Table sort, pagination checks
	 * - Table column customizer checks
	 * - Table apply filter action and assert relevant tickets in the table + filter toggle btn
	 * - View switch and table update
	 * - Bulk actions
	 * - Export actions
	 * - In-cell dropdown updates - status, priority, assign-to
	 */

	/* Advanced Filter/Sort Enhancments cases */

	/* 4. Advanced filter cases */

	test('Check if count API call is reduced when ticket filters enhancements is enabled in the account', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		const stub = sinon.stub();
		let APIRequestCount = 0;

		this.server.get('/api/_/tickets', () => {
			APIRequestCount++;
			return {
				tickets: [],
				meta: {
					has_next: true,
					count: 2
				},
			}
		});

		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		assert.equal(APIRequestCount, 1, 'Count API call is reduced with ticket filters v2 feature');
	});

	test('Check if shouldRetryFetch condition is true', async function (assert) {
		this.server.get('/api/_/tickets', DEFAULT_STATE_EMPTY_RESPONSE); // Default state, empty response

		const stub = sinon.stub();
		const customFilterView = await this.store.findRecord('ticket-filter', '2'); // Custom filter view
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		this.set('sampleDataLoaded', true);

		await render(hbs`<ModuleTickets::List
			@modelParams				  = {{this.model.params}}
			@modelView 						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
			@sampleDataLoaded = {{this.sampleDataLoaded}}
		/>`);

		await waitUntil(() => DOM.emptyStateExists, { timeout: 8000 })
		assert.ok(DOM.emptyStateExists, 'Retry fetch called 4 times and then loaded empty state');
	});

	// Load table headers from cache if Workspace matches
	test('should render table headers from localStorage data if workspace matches', async function (assert) {
		const stub = sinon.stub();

		let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
		stubCurrentAccount(TEST_ESM_ACC);
		stubCurrentUser(ESM_TEST_USER);
    await this.store.findAll('workspace');

		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		window.localStorage.setItem('ticketsListTableHeaders::1::1', jsonStringify({workspaceId: 1, headers: ticketTableHeadersFixtures}));

		let APIRequestCount = 0;
		this.server.get('/api/_/tickets/headers', () => {
			APIRequestCount++;
			return { };
		});

		await renderComponent();

		assert.equal(APIRequestCount, 0 , 'table headers are loaded successfully from localStorage');
	});

	test('Should show move in tickets list page', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 11, 9, 12, 23],
					edit_ticket_properties: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties', 'move_tickets']
		});

		const stub = sinon.stub();
		this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await DOM.entityRow.objectAt(0).select();
		assert.notOk(DOM.viewList.isMoveDisabled, 'Move is enabled');
	});

	test('Should show move in disabled state if move_tickets privilege is not present', async function (assert) {
		assert.expect(1);
		await this.store.findAll('workspace');
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true
		});
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 11, 9, 12, 23],
					edit_ticket_properties: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties']
		});

		const stub = sinon.stub();
		this.server.createList('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		setProperties(this, {
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});
		await renderComponent();
		await DOM.entityRow.objectAt(0).select();
		assert.ok(DOM.viewList.isMoveDisabled, 'Move is disabled');
	});

	test('Should open assign to dropdown when multi-select workspaces is enabled', async function (assert) {
		const stub = sinon.stub();
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2, workspace_id: 8 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {},
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select']
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: { manage_tickets: [2, 8, 11, 9, 12, 23] }
			},
			incidentEnabledWorkspaces: [],
		});

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		await DOM.entityRow.objectAt(0).select();
		await DOM.assignTo.trigger.click();
		assert.ok(DOM.assignTo.dropdown.isVisible, 'Assign to dropdown is visible');
	});

	test('Should open assign to dropdown when multi-select workspaces is enabled and basic filter is applied', async function (assert) {
		const stub = sinon.stub();
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2, workspace_id: 8 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		// Mock tickets service to return basic filter view
		const ticketsService = this.owner.lookup('service:tickets');
		// Set a basic filter array format that matches the test data
		ticketsService.viewQueryHash = JSON.stringify([
			{
				condition: 'status',
				operator: 'is_in',
				value: [2],
				type: 'default'
			},
			{
				condition: 'workspace_id',
				operator: 'is_in',
				value: [8],
				type: 'default'
			}
		]);

		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {},
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select']
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: { manage_tickets: [2, 8, 11, 9, 12, 23] }
			},
			incidentEnabledWorkspaces: [],
		});

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		await DOM.entityRow.objectAt(0).select();
		await DOM.assignTo.trigger.click();
		assert.ok(DOM.assignTo.dropdown.isVisible, 'Assign to dropdown is visible');
	});

	test('Should open assign to dropdown when multi-select workspaces is enabled and advanced filter is applied', async function (assert) {
		const stub = sinon.stub();
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2, workspace_id: 8 }, 'withResponder', 'withRequester');

		// Load workspaces first to prevent the setSelectedWorkspaces error
		this.server.loadFixtures('workspaces');
		await this.store.findAll('workspace');

		const advancedFilterView = await this.store.findRecord('ticket-filter', 'advanced_multi_select_workspace');

		// Mock tickets service to simulate advanced filter being applied
		const ticketsService = this.owner.lookup('service:tickets');
		// Set viewAdvancedQueryHash to simulate that advanced filter was applied
		ticketsService.viewAdvancedQueryHash = JSON.stringify({
			all: [
				{
					condition: 'status',
					operator: 'is_in',
					value: [2],
					type: 'default'
				},
				{
					condition: 'workspace_id',
					operator: 'is_in',
					value: [8],
					type: 'default'
				}
			]
		});

		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {},
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select']
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: { manage_tickets: [2, 8, 11, 9, 12, 23] }
			},
			incidentEnabledWorkspaces: [],
		});

		this.setProperties({
			model: { view: advancedFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		await DOM.entityRow.objectAt(0).select();
		await DOM.assignTo.trigger.click();
		assert.ok(DOM.assignTo.dropdown.isVisible, 'Assign to dropdown is visible');
	});

	test('MSP_ENV: Page render basic checks for msp mode', async function (assert) {
		// Arrange
		this.server.loadFixtures('tickets');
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
		let ticketFields = A(this.server.db.ticketFormFields);
		ticketFields.push(workspaceField)
		this.server.get('/api/_/ticket_form_fields', () => ({ ticket_fields: ticketFields}));
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		const expectedTicketsCount = 15;
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		stubCurrentAccount({ ...TEST_ACCOUNT, msp: true});
		stubCurrentUser(ESM_TEST_USER)

		// Act
		await renderComponent();

		// Assert
		assert.ok(DOM.tableExists, 'Tickets table exists as expected');
		assert.ok(DOM.tableOptionsExists, 'Table options exists as expected');
		assert.equal(DOM.currentViewName, this.intl.t('fs.common.module_views.default_views.new_and_my_open', { "module" : this.intl.t('fs.modules.Tickets')}), `Current view name is 'New & My Open Tickets' as expected`);
		assert.equal(DOM.numTableRows, expectedTicketsCount, 'Expected tickets in the table = 11');
	});

	test('MSP_ENV: should not render Change client if ticket is not in default client under msp mode', async function (assert) {
		const stub = sinon.stub();
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2, workspace_id: 8 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {},
			isMultiWorkspaceMode: true,
			msp: true
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: { manage_tickets: [2, 8, 11, 9, 12, 23] }
			},
			incidentEnabledWorkspaces: [],
		});

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		await DOM.entityRow.objectAt(0).select();
		assert.notOk(DOM.viewList.isMoveVisible, 'Change client is not visible as selected ticket is not in default client in msp mode');
	});

	test('MSP_ENV: should render Change client if ticket is in default client under msp mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {},
			isMultiWorkspaceMode: true,
			msp: true
		});

		stubCurrentUser({
			privileges: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'],
			scoped_privileges: { 0: ['manage_tickets', 'edit_ticket_properties', 'delete_ticket'] },
			preferences: { shortcuts_enabled: true },
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: { manage_tickets: [2, 8, 11, 9, 12, 23] }
			},
			incidentEnabledWorkspaces: [],
		});

		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2, workspace_id: 2 }, 'withResponder', 'withRequester');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		// Act
		await renderComponent();

		await DOM.entityRow.objectAt(0).select();

		assert.ok(DOM.viewList.isMoveVisible, 'Change client is visible as selected ticket is in default client in msp mode');
	});

	test('MSP_ENV: Export fields are rendered', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['created_by_field'] });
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
      "business_workspace": false
     }] });
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord(
			'ticket-filter',
			'new_and_my_open'
		);

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub,
		});

		await renderComponent();

		assert.ok(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is visible as expected, since the user has privilege'
		);
		await TicketsList.clickExportTicketsBtn();

		assert.ok(
			TicketsList.exportFields.requesterVIP,
			'Requester VIP field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterLocation,
			'Requester Location field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterName,
			'Requester Name field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterEmail,
			'Requester Email field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.clientStatus,
			'Client status field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.createdBy,
			'Created by field is visible in export fields'
		);

		assert.equal(
			TicketsList.exportFields.requesterVIPText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_vip'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterLocationText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_location'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterNameText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_name'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterEmailText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_email'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.clientStatusText,
			this.intl.t('fs.common.export_fields.ticket_fields.client_status'),
			'Client status field has expected text'
		);
	});

	test('Export fields are rendered', async function (assert) {
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord(
			'ticket-filter',
			'new_and_my_open'
		);

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub,
		});

		await renderComponent();

		assert.ok(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is visible as expected, since the user has privilege'
		);
		await TicketsList.clickExportTicketsBtn();

		assert.ok(
			TicketsList.exportFields.requesterVIP,
			'Requester VIP field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterLocation,
			'Requester Location field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterName,
			'Requester Name field is visible in export fields'
		);
		assert.ok(
			TicketsList.exportFields.requesterEmail,
			'Requester Email field is visible in export fields'
		);
		assert.notOk(
			TicketsList.exportFields.clientStatus,
			'Client status field is visible in export fields'
		);

		assert.equal(
			TicketsList.exportFields.requesterVIPText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_vip'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterLocationText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_location'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterNameText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_name'),
			'Requester VIP field has expected text'
		);
		assert.equal(
			TicketsList.exportFields.requesterEmailText,
			this.intl.t('fs.common.export_fields.ticket_fields.requester_email'),
			'Requester VIP field has expected text'
		);
	});

	test('Should render skill field in export section when skill feature is enabled', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_WITH_SKILL_ENABLED);
		this.server.loadFixtures('tickets');
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord(
			'ticket-filter',
			'new_and_my_open'
		);

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub,
		});

		await renderComponent();
		assert.ok(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is visible as expected, since the user has privilege'
		);
		await TicketsList.clickExportTicketsBtn();

		assert.ok(
			TicketsList.exportFields.skill,
			'Skill field is visible in export fields'
		);
	});

	test('Should render skill column with skill data when skill selected from Column customizer', async function (assert) {
		assert.expect(4);
		
		this.server.get('/api/_/tickets/headers', () => {
			const baseHeaders = this.server.schema.ticketTableHeaders.all().models.map(h => h.attrs);
			baseHeaders.push({
				name: 'skill_name',
				position: 21,
				nested: null,
				selected: true,
				fixed: null,
				field_type: null,
				date_only: null,
				frozen: false,
				label: 'Skill',
				include: null,
				default: true,
				key: 'skill_name',
				id: 'skill_name'
			});
			return { headers: baseHeaders };
		});
		
		this.server.createList('ticket', 3, { 
			type: 'Incident', 
			status: 2, 
			source: 2, 
			priority: 2,
			skill: {
				intent: 'technical_issue',
				entities: ['hardware', 'laptop']
			},
			skillIntent: 'technical_issue',
			skillEntities: ['hardware', 'laptop']
		}, 'withResponder', 'withRequester');
		
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		assert.ok(DOM.skillHeaderExists, 'Skill column header exists');
		assert.ok(DOM.skillHeaderIconExists, 'Skill column header contains freddy icon');
		assert.ok(DOM.skillHeaderText.includes('Skill'), 'Skill column header shows "Skill" label');
		assert.equal(DOM.numSkillCells, 3, 'Three skill cells are rendered');
	});

	test('Should hide export button when user does not have export_tickets privilege in privileged workspaces', async function (assert) {
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
		
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select', 'msp_client_acl']
		});
		
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [2, 8, 11, 9, 12, 23],
					edit_ticket_properties: [2, 8, 11, 9, 12, 23]
					// Note: export_tickets privilege is not present in privileged_workspaces
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties'] // export_tickets not in general privileges either
		});
		
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		
		assert.notOk(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is hidden when user does not have export_tickets privilege in privileged workspaces'
		);
	});

	test('Should show export button when user has export_tickets privilege in at least one privileged workspace', async function (assert) {
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
		
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select', 'msp_client_acl']
		});
		
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [2, 8, 11, 9, 12, 23],
					edit_ticket_properties: [8, 11, 9, 12, 23],
					export_tickets: [11] // User has export_tickets privilege in only one workspace
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties', 'export_tickets']
		});
		
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		
		assert.ok(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is visible when user has export_tickets privilege in at least one privileged workspace'
		);
	});

	test('Should show the assign to dropdown when assignment policy is enabled', async function (assert) {
		const stub = sinon.stub();
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');

		stubCurrentAccount({ features: ['route_iq'], assignmentPolicyEnabledWorkspaces: [1] });

		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();

		await DOM.entityRow.objectAt(0).select();
		await DOM.assignTo.trigger.click();
		
		assert.ok(DOM.assignTo.dropdown.isVisible, 'Assign to dropdown is visible');
		
		// Switch to agents tab to see the assign using policy button
		await click('.agent-tab .tab-title.has-content-count');
		assert.dom('.assign-using-policy-btn.ember-power-select-option').exists('Assign using policy button exists in agents tab');
  });

	test('Should show export button when client ACL is enabled in single workspace mode with export_tickets privilege', async function (assert) {
		this.server.loadFixtures('tickets');
		await this.store.findAll('workspace');
		
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: false,
			temp_features: ['msp_client_acl']
		});
		
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [2],
					edit_ticket_properties: [2],
					export_tickets: [2] // User has export_tickets privilege for workspace id 2
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties', 'export_tickets']
		});
		
		const stub = sinon.stub();
		const defaultFilterView = await this.store.findRecord('ticket-filter', 'new_and_my_open');
		
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		await renderComponent();
		
		assert.ok(
			TicketsList.isExportTicketsBtnVisible,
			'Export button is visible when client ACL is enabled in single workspace mode and user has export_tickets privilege for workspace id 2'
		);
	});

	test('Should correctly populate advanced filter with ITAM fields from saved filter', async function (assert) {
		// Override the association fields endpoint to return the correct format for this test
		// The default endpoint returns the full array, but the component expects an object
		this.server.get('/api/_/ticket-association-fields', () => {
			return ticketAssociationFields[0];
		});
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		stubCurrentAccount({ 
			...TEST_ACCOUNT, 
			isMultiWorkspaceMode: true,
			temp_features: ['msp_ws_multi_select'],
			hasFeature: () => {
				return true;
			}
		});
		
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tickets: [2, 8, 11, 9, 12, 23],
					edit_ticket_properties: [2, 8, 11, 9, 12, 23]
				}
			},
			privileges: ['manage_tickets', 'edit_ticket_properties']
		});

		await this.store.findAll('workspace');
		const advancedFilterView = await this.store.findRecord('ticket-filter', 'advanced_filter_with_itam_fields');

		const params = { 
			...DEFAULT_PARAMS, 
			advanced_query_hash: advancedFilterView.advancedQueryHash 
		};

		this.setProperties({
			model: {
				view: advancedFilterView,
				params
			},
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});

		await renderComponent();

		// Wait for all async operations (including association fields fetch) to complete
		await settled();
		
		// Wait a bit more to ensure autocomplete API calls for field values complete
		// This covers the setValueFromAPI calls for both nested and non-nested ITAM fields
		await new Promise(resolve => setTimeout(resolve, 100));

		assert.ok(
			AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.length > 0,
			'Advanced filter sections are rendered'
		);

		// Verify associated inventory section exists (with nested ITAM device field)
		const associatedInventorySection = document.querySelector('#query-filter-section-associated_inventory');
		assert.ok(associatedInventorySection, 'Associated inventory filter section exists');

		// Verify impacted services section exists  
		const impactedServicesSection = document.querySelector('#query-filter-section-impacted_itam_services');
		assert.ok(impactedServicesSection, 'Impacted ITAM services filter section exists');

		// Verify nested filter row exists for ITAM devices
		assert.ok(
			AdvancedViewQueryForm.advancedQueryFormSection.enhancedNestedFilterContainer.length > 0,
			'Nested filter row for ITAM devices is rendered'
		);
	
		// Verify the 'Inventory category' dropdown shows 'Devices' as selected
		const categoryDropdownValue = associatedInventorySection.querySelector('[data-test-field-name="associated_itam_category"] .ember-power-select-selected-item');
		assert.ok(categoryDropdownValue, 'Inventory category dropdown has selected value');
		assert.ok(categoryDropdownValue.textContent.trim().toLowerCase().includes('devices'), 'Inventory category dropdown shows "Devices" as selected');

		// Verify the operator "is" is selected for category field
		const categoryOperator = associatedInventorySection.querySelector('.condition-field-row-associated_itam_category .condition-options .fs-multiple-option-text');
		assert.ok(categoryOperator.textContent.trim().toLowerCase().includes('is'), 'Category operator is "is"');

		// Verify associated_itam_devices autocomplete field has value
		const deviceAutocompleteField = associatedInventorySection.querySelector('[data-test-field-name="associated_itam_devices"]');
		assert.ok(deviceAutocompleteField, 'Associated ITAM devices autocomplete field exists');
		
		// Verify the operator "includes" is selected for device field
		const deviceOperator = associatedInventorySection.querySelector('.nested-condition-field-row-associated_itam_devices .condition-options .fs-multiple-option-text');
		assert.ok(deviceOperator.textContent.trim().toLowerCase().includes('include'), 'Device operator is "includes"');

		// Verify impacted_itam_business_services_types autocomplete field has value
		const businessServiceTypeField = impactedServicesSection.querySelector('[data-test-field-name="impacted_itam_business_services_types"]');
		assert.ok(businessServiceTypeField, 'Impacted ITAM business service types autocomplete field exists');
		
		// Verify the operator "includes" is selected for business service type field
		const businessServiceOperator = impactedServicesSection.querySelector('.condition-field-row-impacted_itam_business_services_types .condition-options .fs-multiple-option-text');
		assert.ok(businessServiceOperator.textContent.trim().toLowerCase().includes('include'), 'Business service type operator is "includes"');

		const deviceInputField = associatedInventorySection.querySelector('.nested-filter-wrapper input[type="search"]');
		const businessServiceInputField = impactedServicesSection.querySelector('input[type="search"]');
		
		assert.ok( deviceInputField, 'Device autocomplete field is rendered and interactive');
		assert.ok(businessServiceInputField, 'Business service type autocomplete field is rendered and interactive');
	});

	test('Should correctly populate category field filter with nested sub-category', async function (assert) {
		this.server.createList('ticket', 3, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withResponder', 'withRequester');

		const categoryFilterView = await this.store.findRecord('ticket-filter', 'filter_with_3_level_nesting');

		const params = { 
			...DEFAULT_PARAMS, 
			advanced_query_hash: categoryFilterView.advancedQueryHash 
		};

		this.setProperties({
			model: {
				view: categoryFilterView,
				params
			},
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});
		await renderComponent();
		await settled();

		assert.ok(
			AdvancedViewQueryForm.advancedQueryFormSection.filterSectionContainer.length > 0,
			'Advanced filter sections are rendered'
		);

		// Verify ticket filter section exists
		const ticketFilterSection = document.querySelector('#query-filter-section-ticket');
		assert.ok(ticketFilterSection, 'Ticket filter section exists');

		// Verify the 'Category' dropdown shows 'Hardware' as selected
		const categoryDropdownValue = ticketFilterSection.querySelector('[data-test-field-name="category"] .ember-power-select-selected-item');
		assert.ok(categoryDropdownValue, 'Category dropdown has selected value');
		assert.ok(categoryDropdownValue.textContent.trim().toLowerCase().includes('hardware'), 'Category dropdown shows "Hardware" as selected');

		// Verify the operator "is" is selected for category field
		const categoryOperator = ticketFilterSection.querySelector('.condition-field-row-category .condition-options .fs-multiple-option-text');
		assert.ok(categoryOperator, 'Category operator element exists');
		assert.ok(categoryOperator.textContent.trim().toLowerCase().includes('is'), 'Category operator is "is"');

		// Verify nested filter wrapper exists for sub-category
		const nestedFilterWrapper = ticketFilterSection.querySelector('.nested-filter-wrapper');
		assert.ok(nestedFilterWrapper, 'Nested filter wrapper for sub-category exists');

		// Verify the 'Sub-Category' dropdown shows 'Computer' as selected
		const subCategoryDropdownValue = nestedFilterWrapper.querySelector('[data-test-field-name="sub_category"] .ember-power-select-selected-item');
		assert.ok(subCategoryDropdownValue, 'Sub-Category dropdown has selected value');
		assert.ok(subCategoryDropdownValue.textContent.trim().toLowerCase().includes('computer'), 'Sub-Category dropdown shows "Computer" as selected');

		// Verify the operator "is" is selected for sub-category field
		const subCategoryOperator = nestedFilterWrapper.querySelector('.nested-condition-field-row-sub_category .condition-options .fs-multiple-option-text');
		assert.ok(subCategoryOperator, 'Sub-Category operator element exists');
		assert.ok(subCategoryOperator.textContent.trim().toLowerCase().includes('is'), 'Sub-Category operator is "is"');

		// Action: Click on the Sub-Category condition dropdown to open it
		const subCategoryCondition = nestedFilterWrapper.querySelector('.nested-condition-field-row-sub_category .condition-options .fs-multiple-option-text');
		await click(subCategoryCondition);
		
		// Wait for dropdown options to appear
		await waitUntil(() => document.querySelector('.ember-power-select-options'), { timeout: 3000 });
		
		// Verify dropdown is open and options are visible
		const dropdownOptions = document.querySelectorAll('.ember-power-select-option');
		assert.ok(dropdownOptions.length > 0, 'Sub-Category condition dropdown options are visible');
	});
});
