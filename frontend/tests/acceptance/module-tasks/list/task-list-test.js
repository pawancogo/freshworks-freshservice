import { A } from '@ember/array';
import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { currentURL, settled } from '@ember/test-helpers';
import window, { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import TasksList from 'freshservice/tests/pages/components/module-tasks/list';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_USER = {
	isAdmin: true,
	preferences: { task_ui_preference: 'table' },
	starred_task_filters: [],
	privileges: ['manage_tickets', 'view_problems', 'edit_problems', 'delete_problems'],
};

const TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management'],
};

const ESM_TEST_ACCOUNT = {
	features: ['itil_modules'],
	temp_features: ['workload_management', 'esm_enhancements'],
	isMultiWorkspaceMode: true,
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

module('Acceptance | Task Ember List Page', function (hooks) {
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
		this.server.loadFixtures('task-filters');
		this.server.loadFixtures('task-table-headers');
		this.server.loadFixtures('ticket-task-fields');
		this.server.loadFixtures('problem-task-fields');
		this.server.loadFixtures('change-task-fields');
		this.server.loadFixtures('release-task-fields');

		this.server.get('/api/_/change_task_fields', (schema) => {
			let fields = A(schema.db.changeTaskFields);

			return {
				change_task_fields: fields
			};
		});

		this.server.get('/api/_/workspaces', (schema) => {
			return { workspaces: schema.db.workspaces }
		});

		this.server.get('/api/_/tickets/fetch_drop_down_values', () => {
			return [
				{ "id": 1, "name": "Open" },
				{ "id": 2, "name": "Change Requested" },
				{ "id": 3, "name": "Closed" }]
		});

		this.server.get('/api/_/changes/fetch_drop_down_values', () => {
			return [
				{ "id": 1, "name": "Open" },
				{ "id": 2, "name": "Change Requested" },
				{ "id": 3, "name": "Closed" }]
		});

		clearStorages();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentAccount');
		clearStorages();
	});

	const prepareMockData = ({ server }) => {
		server.create('task', 'withTicketDisplayId', 'withAgent');
		server.create('task', 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');
		server.create('ticket');
		server.create('problem');
	};

	//1.
	test(`Navigate to a URL and verify that it matches the task list default view url`, async function (assert) {
		prepareMockData(this);
		await TasksList.visitPageWithFilter({ view_id: 'my_tasks' });

		assert.equal(currentURL(), TasksList.urls.myTasks, `>>> Url is '${TasksList.urls.myTasks}' as expected`);
	});

	//2.
	test('Should be able to apply filter operation in task list view', async function (assert) {
		assert.expect(8);
		prepareMockData(this);

		await TasksList.visitPageWithFilter({ view_id: 'my_tasks' });
		await FormFields.selectSingle('status', '1'); //Choose first option in dropdown list
		await TcprList.clickApplyFilterBtn(); // Apply filter

		const { order_by: orderBy, order_type: orderType, query_hash } = urlSearchData(currentURL().replace(TasksList.urls.myTasks, ''));
		const queryHash = JSON.parse(query_hash);

		assert.equal(orderBy, 'created_at', `After apply filter, filter param 'order_by' is 'created_at' as expected `);
		assert.equal(orderType, 'desc', `Filter param 'order_type' is 'desc' as expected`);

		let expected = { taskable_type: ['0'], workspace_id: ['1'], owner_id: ['0'], status: ['1'], created_at: 'six_months', parent_workspace_id: ['1'] };

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});
	});

	//3.
	test('Should be able to apply filter operation in task list view (Multi ESM Account)', async function (assert) {
		this.server.create('workspace', 'asGlobalWs', 'asNonDeletable', { agents: [] });
		this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: [] });

		await this.store.findAll('workspace');
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);

		assert.expect(6);
		stubCurrentAccount({
			ESM_TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			workspaceOrderedIds: sortedIds
		});
		prepareMockData(this);

		await TasksList.visitPageWithFilter({ view_id: 'my_tasks' });
		await FormFields.selectSingle('taskable_type', '1');
		await FormFields.selectSingle('workspace_id', '1');
		await FormFields.selectSingle('status', '1');
		await TcprList.clickApplyFilterBtn();

		const { query_hash } = urlSearchData(currentURL().replace(TasksList.urls.myTasks, ''));
		const queryHash = JSON.parse(query_hash);

		let expected = { taskable_type: ['5'], workspace_id: ['2'], owner_id: ['0'], status: ['1'], created_at: 'six_months', parent_workspace_id: ['1'] };

		queryHash.forEach(({ value: actualValue, condition }) => {
			let expectedValue = expected[condition];
			assert.deepEqual(actualValue, expectedValue, `Query param value for '${condition}' is '${actualValue}' as expected`);
		});
	});

	//4.
	test(`Should be able to switch view by clicking one of the views in the view list pane`, async function (assert) {
		prepareMockData(this);

		await TasksList.visitPageWithFilter({ view_id: 'my_tasks' });
		assert.ok(currentURL().startsWith('/tasks/view/my_tasks'), 'Current url is default view');

		await TcprList.burgerMenuTrigger();
		await TcprList.changeTaskViewLink();

		assert.ok(currentURL().startsWith('/tasks/view/my_change_tasks'), 'Current url is my_change_tasks view as expected');
	});

	//5.
	test('Should be able to navigate to the next page on pressing pagination buttons in task list view', async function (assert) {
		this.server.createList('task', 31, { status: 2 });
		await TasksList.visitPageWithFilter({ view_id: 'my_tasks' });
		await TcprList.table.paginationButtons.objectAt(1).select();
		await settled();

		assert.equal(document.querySelectorAll('.et-tr').length, 2, 'Navigated to next page');
	});
});
