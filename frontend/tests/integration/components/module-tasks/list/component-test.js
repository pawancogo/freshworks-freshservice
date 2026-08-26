import sinon from "sinon";
import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { triggerKeyDown } from 'ember-keyboard';
import Response from "ember-cli-mirage/response";
import { setupRenderingTest } from 'ember-qunit';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, waitFor, click } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

// utils
import TimeUtil from 'freshservice/utils/time-util';
import { setModuleDataInLS } from 'freshservice/utils/local-storage';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

// pages
import TcprList from 'freshservice/tests/pages/common/tcpr-list';
import DOM from 'freshservice/tests/pages/components/module-tasks/list';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'my_tasks',
};

module('Integration | Component | module-tasks/list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	async function renderComponent() {
		await render(hbs`<ModuleTasks::List
			@modelParams					= {{this.model.params}}
			@modelView						= {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);
	}

	const TEST_USER = {
		isAdmin: true,
		preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
		privileges: ['manage_tickets', 'manage_agents'],
		starred_task_filters: []
	};

	const PRJ_TEST_ACCOUNT = {
		features: ["fr_project"]
	};

	const WORKSPACE_AUTOCOMPLETE_ACCOUNT = {
		temp_features: ['msp_ws_multi_select'],
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		workspaceOrderedIds: [9, 11, 23, 12, 8, 30]
	}

	const clearStorages = () => {
		window.localStorage?.clear();
		window.sessionStorage?.clear();
		resetStorages();
	};

	const prepareMockData = ({ server }) => {
		server.create('task', 'withTicketDisplayId', 'withAgent');
		server.create('task', 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');
		server.create('ticket');
	};

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspace: false,
			features: ['itil_modules']
		})
		const stub = sinon.stub();

		this.store = this.owner.lookup('service:store');
		this.owner.lookup('service:moment').setLocale('en');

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

		this.server.get('/api/_/changes/fetch_drop_down_values', () => {
			return [
				{ "id": 1, "name": "Open" },
				{ "id": 2, "name": "Change Requested" },
				{ "id": 3, "name": "Closed" }]
		});

		const defaultFilterView = await this.store.findRecord('task-filter', 'my_tasks');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub,
			resetViewQueryParams: stub
		});

		clearStorages();
	});

	hooks.afterEach(function() {
		this.store.unloadAll('workspace');
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentAccount');
		this.model = null;
		delete window.WorkspaceStrategiesUtils;
		clearStorages();
	})

	// 1.
	test('Empty state check For all views', async function (assert) {
		// Arrange
		const expectedEmptyState = {
			text: this.intl.t('fs.tickets.default.no_tickets_in_view')
		};

		// Act
		await renderComponent();

		// Assert
		assert.notOk(DOM.tableExists, 'Table is not present as expected');
		assert.equal(DOM.emptyState.text, expectedEmptyState.text, `Empty state text '(${expectedEmptyState.text})' appears as expected`);
	});

	// 2
	test('Page render basic checks - Task list view', async function (assert) {
		// Arrange
		let TEST_ESM_ACC = wsAccountSetup(this.server, this.store);
    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
      TEST_ESM_ACC,
      workspaceOrderedIds: sortedIds
    });
		await this.store.findAll('workspace');

		const expectedTasksCount = 9;
		const dateTimeFormats = this.owner.lookup("service:date-time-formats");
		const format = dateTimeFormats.getFormat['dateTimeAtWithoutDayFormatted'];
		const moment = this.owner.lookup('service:moment');

		this.server.createList('task', expectedTasksCount);
		this.server.loadFixtures('agents_groups');

		let expectedColumnsCount = A(this.server.db.taskTableHeaders).filterBy('selected', true).length,
			expectedFrozenColumnsCount = A(this.server.db.taskTableHeaders).filterBy('frozen', true).length,
			firstTask = A(this.server.db.tasks)[0],
			agentsGroup = A(this.server.db.agentsGroups)[0],
			firstTaskTitle = firstTask.title.trim() + ' #' + firstTask.human_display_id,
			firstTaskStatus = firstTask.status_name,
			firstTaskDueDate = TimeUtil.formatDate(firstTask.due_date, format, moment),
			firstTaskCreatedAt = TimeUtil.formatDate(firstTask.created_at, format, moment),
			firstTaskAssignedto = A(agentsGroup.groups).findBy('id',1).name + ' / ' + A(agentsGroup.agents).findBy('id',2).name;

		// Act
		await renderComponent();

		// Assert
		let numFrozenCols = DOM.tableHeaderCols.filterBy('frozen').length;

		assert.ok(DOM.tableExists, 'Tasks table exists as expected');
		assert.ok(DOM.tableOptionsExists, 'Table options exists as expected');

		assert.equal(DOM.numTableRows, expectedTasksCount, `Expected tasks in the table = ${expectedTasksCount}`);
		assert.equal(DOM.numTableCols, expectedColumnsCount, `Expected columns in the table = ${expectedColumnsCount}`);
		assert.equal(numFrozenCols, expectedFrozenColumnsCount, `Expected frozen column count = ${expectedFrozenColumnsCount}`);

		assert.equal(DOM.tableRows[0].titleText, firstTaskTitle, 'Title column displayed as expected');
		assert.equal(DOM.tableRows[0].statusReadOnlyText, firstTaskStatus, 'Status column displayed as expected');
		assert.equal(DOM.tableRows[0].assignToReadOnlyText, firstTaskAssignedto, 'Assigned-to column displayed as expected');
		assert.equal(DOM.tableRows[0].dueDateText, firstTaskDueDate, 'Due date column displayed as expected');
		assert.equal(DOM.tableRows[0].createdAtText, firstTaskCreatedAt, 'Created at column displayed as expected');
	})

	// 3
	test('Page should display flash error message in case the header call fails', async function (assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger'),
			expectedMsg = this.intl.t('fs.tickets.failure.table_headers_fetch');

		this.server.get('/api/_/tasks/headers', {}, 500);

		await renderComponent();

		// Assert
		assert.ok(await errorFlashSpy.calledWith(expectedMsg), 'Error message displayed');
	});

	// 4.
	test('Should render task sidebar', async function (assert) {
		prepareMockData(this);

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');
		assert.equal(DOM.modalTitleText, '#TSK-1');
		await DOM.modalPageNavBtn();
		assert.equal(DOM.modalTitleText, '#TSK-2');
		await DOM.modalCloseBtn();
		assert.notOk(DOM.taskShowModal, 'Task Modal closed');
	});

	test('MSP_ENV: Should render task sidebar', async function (assert) {
		stubCurrentAccount({ msp: true });
		prepareMockData(this);

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');
		assert.equal(DOM.modalTitleText, '#TSK-1');
		await DOM.modalPageNavBtn();
		assert.equal(DOM.modalTitleText, '#TSK-2');
		await DOM.modalCloseBtn();
		assert.notOk(DOM.taskShowModal, 'Task Modal closed');
	});

	//5.
	test('Page should fetch header data from cache if already present', async function (assert) {
		// Arrange
		let expectedColumnsCount = A(this.server.db.taskTableHeaders).filterBy('selected', true).length;
		let configSaveSpy = sinon.spy();

		this.server.createList('task', 1);
		this.server.get('/api/_/tasks/headers', configSaveSpy );

		setModuleDataInLS('tasks', 'tasksListTableHeaders::1::1', this.server.db.taskTableHeaders);

		// Act
		await renderComponent();

		// Assert
		assert.equal(DOM.numTableCols, expectedColumnsCount, `Expected columns in the table = ${expectedColumnsCount}`);
		assert.ok(await configSaveSpy.notCalled, 'Header data not fetched from server');
	});

	//6.
	test('column customization should work as expected in task list view', async function (assert) {
		// Arrange
		let expectedColumnsCount = A(this.server.db.taskTableHeaders).filterBy('selected', true).length;
		this.server.createList('task', 1);

		// Act
		await renderComponent();

		// Assert
		assert.equal(DOM.numTableCols, expectedColumnsCount, `Expected columns in the table = ${expectedColumnsCount}`);

		// Act
		await DOM.openColumnCustomizer();
		DOM.toggleColumnFromCC('Status');
		await DOM.updateColumnCustomization();

		// Assert
		assert.equal(DOM.numTableCols, expectedColumnsCount - 1, `selected columns reduced to ${expectedColumnsCount - 1}`);
		assert.notOk(DOM.isStatusColumnVisible, 'Status column is not visible as expected');
	});

	//7.
	test('Should render the bulk action toolbar - Task list view', async function (assert) {
		const successFlashSpy = spyFlashMessage('success');

		this.server.put('/api/_/tasks/update_multiple', () => {
			return { "success": true }
		});

		// Arrange
		prepareMockData(this);
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		// Act
		await renderComponent();
		await DOM.tableRows[0].clickCb();
		await DOM.openBulkUpdate();

		// Assert
		assert.ok(DOM.bulkActionsModalExists, `Bulk Action Modal visible`);
		await DOM.bulkUpdate();
		assert.ok(successFlashSpy.calledOnce, 'Success Toaster Message shown');
	});

	// 8.
	test('Should be able to delete task in task side modal', async function (assert) {
		prepareMockData(this);
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');

		await DOM.modalMoreBtn();
		await DOM.modalDeleteBtn();
		assert.ok(DOM.isConfirmModalVisible, 'Task Confirm Modal visible');

		await DOM.confirmModalDeleteBtn();
		assert.ok(successFlashSpy.calledOnce, 'Delete success toaster message shown');
	});

	//9.
	test('Should be able to edit task in task side modal', async function (assert) {
		prepareMockData(this);
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		await DOM.modalMoreBtn();
		await DOM.modalEditBtn();
		await DOM.fillModalDescription("Desc");
		await DOM.editFormSubmit();

		assert.ok(successFlashSpy.calledOnce, 'Edit success toaster message shown');
	});

	//10.
	test('Should be able to change task status in task side modal', async function (assert) {
		prepareMockData(this);
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		await FormFields.selectBasicDropdownByClassName('task-status-btn', 'In Progress');

		assert.ok(successFlashSpy.calledOnce, 'Success Toaster Message shown for task status update');
	});

	//11.
	test('Should be able to do bulk action in task list view', async function (assert) {
		this.server.put('/api/_/tasks/update_multiple', () => {
			return { "success": true }
		});

		// Arrange
		prepareMockData(this);
		const successFlashSpy = spyFlashMessage('success');
		const defaultFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
		});

		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleTasks::List
			@modelParams					= {{this.model.params}}
			@modelView						=  {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);

		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionAssignTo();
		await DOM.moveToAgentSection();
		await DOM.agentsTab.objectAt(0).selectAgent();
		assert.equal(successFlashSpy.callCount, 1, 'Assign to success toaster message shown');

		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionMarkAsCompleted();
		assert.equal(successFlashSpy.callCount, 2, 'Mark as completed success toaster message shown');

		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionDeleteBtn();
		await DOM.confirmModalDeleteBtn();
		assert.equal(successFlashSpy.callCount, 3, 'Delete success toaster message shown');
	});

	//12.
	test(`Should be able to create view in task list page`, async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectSingle('status', '1'); //Choose first option in dropdown list
		await FormFields.selectSingle('created_at', 3);
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView();
		await TcprList.viewSaveAsFormSubmitBtn(); // Save as new view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in Task list page');
	});

	//13.
	test(`Should be able to update view in ember task list page`, async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		const customFilterView = await this.store.findRecord('task-filter', '100');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await FormFields.selectSingle('status', '2');
		await FormFields.selectSingle('created_at', 4);
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.updateView(); // update view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')), 'Updated the view in Task list page');
	});

	//14.
	test(`Should be able to delete view in ember task list page`, async function (assert) {
		const successFlashSpy = spyFlashMessage('success');
		const customFilterView = await this.store.findRecord('task-filter', '100');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));
		await TcprList.deleteView(); // delete view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.deleted')), 'Deleted the view in problem list page');
	});

	//15.
	test('Should perform sort actions in task list view', async function (assert) {
		const stub = sinon.stub();
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: stub
		});

		for(let i = 1; i < 4; i++) {
			this.server.create('task', 'withTicketDisplayId', 'withAgent', { status: i});
		}

		await renderComponent();
		await document.querySelector('.cell_default_status_header [data-test-id="sort-indicator"]').click()

		assert.ok(stub.calledOnce, 'Page refresh occurs after successful sort action');
	});

	//16.
	test('Should be able to change task status via quick action status dropdown', async function (assert) {
		this.server.create('task', 'withTicketDisplayId', 'withAgent', 'withTicketTaskableType');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await FormFields.selectBasicDropdownByClassName('status-list-trigger', 'In Progress');
		const expectedTask = this.store.peekRecord('task', '1');

		assert.equal(expectedTask.status, 2, 'Task Status Updated');
	});

	//17.
	test('Should display error toaster message when bulk delete & mark as completed api call fails', async function (assert) {
		this.server.delete('api/_/tasks/delete_multiple', {}, 500);
		this.server.put('/api/_/tasks/update_multiple', {}, 500);

		prepareMockData(this);
		const dangerFlashSpy = spyFlashMessage('danger');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionDeleteBtn();
		await DOM.confirmModalDeleteBtn();
		assert.ok(dangerFlashSpy.calledOnce, 'Delete failure toaster message shown');

		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionMarkAsCompleted();
		assert.ok(dangerFlashSpy.calledTwice, 'Mark as completed failure toaster message shown');
	});

	//18.
	test('Should display failed list modal in list view', async function (assert) {
		this.server.put('/api/_/tasks/update_multiple', (schema, request) => {
			let selectedRowIds = JSON.parse(request.requestBody).ids;
			let bulkFailedItemsHash = [{ ids: selectedRowIds }];
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 2 };
		});

		// Arrange
		prepareMockData(this);
		const dangerFlashSpy = spyFlashMessage('danger');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleTasks::List
			@modelParams					= {{this.model.params}}
			@modelView						=  {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);

		await DOM.tableRows[0].clickCb();
		await DOM.tableRows[1].clickCb();
		await DOM.openBulkUpdate();
		await DOM.bulkUpdate();

		await click('.flash-message .hyperlink-btn');
		assert.ok(dangerFlashSpy.calledOnce, 'Bulk Action failure toaster message shown');
		assert.ok(DOM.bulkActionsFailedModal, "Bulk Actions failed list modal visible");

		await DOM.closeBulkActionsFailedModal();
		assert.notOk(DOM.bulkActionsFailedModal, "Bulk Actions failed list modal not visible");
	});

	// 19.
	test('Should show project task show modal in task list view', async function (assert) {
		stubCurrentAccount(PRJ_TEST_ACCOUNT);
		this.server.create('task', 'withAgent', 'withProjectTask');

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');
	});

	//20.
	test(`Should be able to toggle sidebar by clicking filter icon in task list page`, async function (assert) {
		await renderComponent();
		assert.ok(TcprList.filterPaneExists, 'Filter pane exists');

		await TcprList.clickFilterToggle();
		assert.notOk(TcprList.filterPaneExists, 'filter pane not exists');
	});

	//21.
	test('Should be able to move the highlighter by pressing arrow keys & able to select rows by pressing x key', async function (assert) {
		prepareMockData(this);

		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});
		await renderComponent();
		let firstRow = document.querySelector('.highlight-marker');

		await triggerKeyDown('ArrowDown');
		let secondRow = document.querySelector('.highlight-marker');

		assert.notEqual(firstRow, secondRow, 'Highlight Marker Moved to next row');
		assert.notOk(DOM.bulkActionToolBarVisible, 'Bulk Action toolbar is not visible');

		await triggerKeyDown('x');
		assert.ok(DOM.bulkActionToolBarVisible, 'Bulk Action toolbar is visible');
	});

	//23.
	test('Should able to show partial response message for bulk delete', async function (assert) {
		this.server.delete('/api/_/tasks/delete_multiple', (schema, request) => {
			let selectedRowIds = request.queryParams.ids.split(',');
			let bulkFailedItemsHash = [{ ids: selectedRowIds }];
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 2 };
		});

		// Arrange
		prepareMockData(this);
		const dangerFlashSpy = spyFlashMessage('danger');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleTasks::List
			@modelParams					= {{this.model.params}}
			@modelView						=  {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);

		await DOM.tableRows[0].clickCb();
		await DOM.tableRows[1].clickCb();
		await DOM.bulkActionDeleteBtn();
		await DOM.confirmModalDeleteBtn();

		assert.ok(dangerFlashSpy.calledOnce, 'Delete Partial Failure Toaster Message shown');

		await click('.flash-message .hyperlink-btn');
		assert.ok(DOM.bulkActionsFailedModal, "Bulk Actions failed list modal visible");

		await DOM.closeBulkActionsFailedModal();
		assert.notOk(DOM.bulkActionsFailedModal, "Bulk Actions failed list modal not visible");
	});

	//24.
	test("Should be able to redirect to default view in ember task list page if the user don't have access", async function (assert) {
		const failureFlashSpy = spyFlashMessage('danger');
		const customFilterView = await this.store.findRecord('task-filter', '100');
		this.setProperties({
			model: { view: customFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await FormFields.selectSingle('status', '2');
		await FormFields.selectSingle('created_at', 4);
		await TcprList.clickApplyFilterBtn(); // Apply filter
		await TcprList.saveAsNewView(); // Save as new view

		let agentGroupOption = document.querySelectorAll('[data-test-field-name="visibility"] .form-field')[2];
		await click(agentGroupOption.querySelector('input'));

		await FormFields.selectSingle('groupId', 1);
		await TcprList.viewSaveAsFormSubmitBtn();
		assert.ok(failureFlashSpy.calledOnce, 'Created new view but redirected to default view');
	});

	//25.
	test('Should be able to show failure toaster messgae when status update api calls fails', async function (assert) {
		this.server.put('/api/_/tickets/:id/tasks/:task_id', {}, 500);

		prepareMockData(this);
		const failureFlashSpy = spyFlashMessage('danger');

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		await FormFields.selectBasicDropdownByClassName('task-status-btn', 'In Progress');

		assert.ok(failureFlashSpy.calledOnce, 'Failure Toaster Message shown for task status update');
	});

	//26.
	test('Should display partial error toaster message when mark as completed api call fails', async function (assert) {
		this.server.put('/api/_/tasks/update_multiple', (schema, request) => {
			let selectedRowIds = JSON.parse(request.requestBody).ids;
			let bulkFailedItemsHash = [{ ids: selectedRowIds }];
			return { "success": "partial", "errors": bulkFailedItemsHash, failed_count: 2 };
		});

		prepareMockData(this);
		const dangerFlashSpy = spyFlashMessage('danger');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();
		await DOM.tableRows[0].clickCb();
		await DOM.bulkActionMarkAsCompleted();
		assert.ok(dangerFlashSpy.calledOnce, 'Mark as completed failure toaster message shown');

		await DOM.tableRows[0].clickCb();
		await DOM.tableRows[1].clickCb();
		await DOM.bulkActionMarkAsCompleted();
		assert.ok(dangerFlashSpy.calledTwice, 'Mark as completed failure toaster message shown');
	});

	//27.
	test('Should be able to show failure toaster message for task count api fails', async function (assert) {
		this.server.get('/api/_/tasks', (schema, request) => {
			if (request?.queryParams?.only === 'count') {
				return new Response(500, {}, {});
			}
			return {
				tasks: schema.db.tasks,
				meta: {
					has_next: true
				},
			}
		});

		this.server.createList('task', 31, { status: 2 });

		const dangerFlashSpy = spyFlashMessage('danger');
		const changeFilterView = await this.store.findRecord('task-filter', 'all_change_tasks');
		this.setProperties({
			model: { view: changeFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();
		assert.ok(dangerFlashSpy.calledOnce, 'Failure toastr message is displayed as expected');
	});

	test('Should be able to delete task from task side modal', async function (assert) {
		prepareMockData(this);
		const successFlashSpy = spyFlashMessage('success');
		const ticketFilterView = await this.store.findRecord('task-filter', 'all_ticket_tasks');
		this.setProperties({
			model: { view: ticketFilterView, params: DEFAULT_PARAMS },
		});

		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleTasks::List
			@modelParams					= {{this.model.params}}
			@modelView						=  {{this.model.view}}
			@updateIndexPage 			= {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
		/>`);

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');

		await DOM.modalMoreBtn();
		await DOM.modalDeleteBtn();
		await DOM.confirmModalDeleteBtn();

		assert.ok(successFlashSpy.calledOnce, 'Deleted Successfully')
	});

	test('BR on Task Delete: Should show error message when backend returns violated_business_rules', async function (assert) {
		assert.expect(2);

		const expectedMessage = "Business Rules Violated - task can't be deleted";

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		prepareMockData(this);
		const dangerFlash = spyFlashMessage('danger');
		const ticketFilterView = await this.store.findRecord('task-filter', 'all_ticket_tasks');
		this.setProperties({
			model: { view: ticketFilterView, params: DEFAULT_PARAMS },
		});

		await renderComponent();

		await DOM.tableRows.objectAt(0).openTaskLink();
		await waitFor('.task-modal');
		assert.ok(DOM.taskShowModal, 'Task Modal Opened');

		await DOM.modalMoreBtn();
		await DOM.modalDeleteBtn();

		// Mock to return violated_business_rules error
		this.server.delete('/api/_/tickets/:id/tasks/:taskId', function () {
			return new Response(
				400,
				{},
				{
					errors: [{
						message: 'Business Rules Violated',
						description: {
							custom_validation: expectedMessage
						},
						code: 'violated_business_rules'
					}]
				}
			);
		});

		await DOM.confirmModalDeleteBtn();

		assert.ok(dangerFlash.calledOnceWith(expectedMessage), 'Error message matches BR violation');
	});

	test(`Should be able to click parent type as ticket for taskable type in task list page`, async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getMultiSelectWorkspaceInputType: function() {
				return 'multi-select-dropdown-field';
			},
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		};

		const workspacesList = [...workspaceListData.workspaces, { id: 1, name: 'Global', state: 'active' }];
		await this.store.pushPayload({ workspaces: workspacesList });
		stubCurrentAccount({...WORKSPACE_AUTOCOMPLETE_ACCOUNT, workspaces: workspacesList});
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectSingle('taskable_type', '1'); //Choose second option ticket in dropdown list
		await FormFields.selectSingle('workspace_id', 1);
		await FormFields.selectSingle('workspace_id', 2);
		await FormFields.selectSingle('parent_workspace_id', 1);
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView();

		let multiWorkspacesOption = document.querySelectorAll('[data-test-field-name="visibility"] .form-field')[1];
		await click(multiWorkspacesOption.querySelector('input'));

		assert.dom('[data-test-field-name="visibility"] .form-field:nth-of-type(2) label').hasText(this.intl.t('fs.common.all_agents_in_selected_workspace'));

		await TcprList.viewSaveAsFormSubmitBtn(); // Save as new view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in Task list page');
	});

	test(`MSP_ENV: Should not be able to see parent workspace id if parent type is ticket for taskable type in task list page in MSP mode`, async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getMultiSelectWorkspaceInputType: function() {
				return 'multi-select-dropdown-field';
			},
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		};

		const workspacesList = [...workspaceListData.workspaces, { id: 1, name: 'Global', state: 'active' }];
		await this.store.pushPayload({ workspaces: workspacesList });
		stubCurrentAccount({...WORKSPACE_AUTOCOMPLETE_ACCOUNT, workspaces: workspacesList, msp: true});
		await renderComponent();

		await FormFields.selectSingle('taskable_type', '1'); //Choose second option ticket in dropdown list
		await TcprList.clickApplyFilterBtn();
		assert.dom('[data-test-field-name="parent_workspace_id"]').doesNotExist('Parent workspace id is not visible');
	});

	test(`Should be able to open assign to dropdown when multi-select workspaces is enabled`, async function (assert) {
		prepareMockData(this);

		window.WorkspaceStrategiesUtils = {
			getMultiSelectWorkspaceInputType: function() {
				return 'multi-select-dropdown-field';
			},
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		};

		const workspacesList = [...workspaceListData.workspaces, { id: 1, name: 'Global', state: 'active' }];
		await this.store.pushPayload({ workspaces: workspacesList });
		stubCurrentAccount({...WORKSPACE_AUTOCOMPLETE_ACCOUNT, workspaces: workspacesList});
		stubCurrentUser({
			...TEST_USER,
			userData: {
				privileged_workspaces: {
					manage_tasks: [8, 11, 9, 12, 23]
				}
			}
		});
		const ticketFilterView = await this.store.findRecord('task-filter', 'all_ticket_tasks');
		this.setProperties({
			model: { view: ticketFilterView, params: DEFAULT_PARAMS },
		});
		await renderComponent();

		await DOM.tableRows.objectAt(0).clickCb();
		await DOM.assignTo.trigger.click();
		assert.ok(DOM.assignTo.dropdown.isVisible, 'Assign to dropdown is visible');
	});

	test('should show workspace reordered list in the dropdown', async function (assert) {
		stubCurrentUser(TEST_USER);
		const workspacesList = [...workspaceListData.workspaces, { id: 1, name: 'Global', state: 'active' }];
		await this.store.pushPayload({ workspaces: workspacesList });
		stubCurrentAccount({
			temp_features: [],
			isSingleWsMode: false,
			isMultiWorkspaceMode: true,
			workspaces: workspacesList,
			workspaceOrderedIds: [9, 11, 23, 12, 8, 30]
		});
		await renderComponent();
		await TcprList.workspaceDropdown();
		assert.equal(TcprList.workspaceOptions[1].text, 'Sample Test workspace');
		assert.equal(TcprList.workspaceOptions[2].text, 'Facilities Admin');
	});

	test('should open task modal when parent_id, task_id, task_type query params are present', async function (assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspace: false,
			features: ['itil_modules'],
			temp_features: ['itsm_task_search']
		})
		// Arrange
		prepareMockData(this);
		const task = this.server.db.tasks[0];
		const ticket = this.server.db.tickets[0];

		// Mock the router service with query params
		// eslint-disable-next-line
		const routerService = this.owner.lookup('router:main');
		routerService.currentRoute = {
			queryParams: {
				parent_id: ticket.display_id,
				task_id: task.id,
				task_type: 'ticket'
			}
		};

		// Act
		await renderComponent();

		// Assert
		assert.ok(DOM.taskShowModal, 'Task modal should be visible');
		assert.notOk(DOM.pagination, 'Pagination should be hidden in modal');
	});

	test('should hide the modal when task is not found and throw not found error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger'),
		expectedMsg = this.intl.t('fs.common.modules.tasks.task_not_found');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspace: false,
			features: ['itil_modules'],
			temp_features: ['itsm_task_search']
		})
		// Arrange
		prepareMockData(this);
		const task = this.server.db.tasks[0];
		const ticket = this.server.db.tickets[0];

		// Mock the router service with query params
		// eslint-disable-next-line
		const routerService = this.owner.lookup('router:main');
		routerService.currentRoute = {
			queryParams: {
				parent_id: ticket.display_id,
				task_id: task.id,
				task_type: 'ticket'
			}
		};

		this.server.get(`/api/_/tickets/${ticket.display_id}/tasks/${task.id}`, {}, 404);

		await renderComponent();

		// Assert
		assert.notOk(DOM.taskShowModal, 'Task modal should not be visible');
		assert.ok(await errorFlashSpy.calledWith(expectedMsg), 'Error message displayed');
	});

	// Test for isTasksGlobalSearchEnabled = true: re-route to page 1 when no results on page > 1
	test('Should re-route to page 1 when isTasksGlobalSearchEnabled is true and empty results on page > 1', async function (assert) {
		const expectedEmptyStateMsg = this.intl.t('fs.tickets.default.no_tickets_in_view');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspace: false,
			features: ['itil_modules'],
			temp_features: ['itsm_task_search']
		});

		this.server.get('/api/_/tasks', () => {
			return {
				tasks: [],
				meta: {
					has_next: false,
					count: null
				}
			};
		});

		// Set page via tasksService since component reads page from tasksService.pageParamsPref
		const tasksService = this.owner.lookup('service:tasks');
		tasksService.pageParamsPref = { page: 2 };

		// Act
		await renderComponent();

		// Assert
		assert.equal(DOM.emptyState.text, expectedEmptyStateMsg, `Empty state text '(${expectedEmptyStateMsg})' appears as expected`);
	});

	test(`MSP_ENV: Should be able to click parent type as ticket for taskable type in task list page and save with no workspaces selected`, async function (assert) {
		window.WorkspaceStrategiesUtils = {
			getMultiSelectWorkspaceInputType: function() {
				return 'multi-select-dropdown-field';
			},
			getsearchVisiblityStrategy: function() {
				return 3;
			}
		};

		const workspacesList = [...workspaceListData.workspaces, { id: 1, name: 'Global', state: 'active' }];
		await this.store.pushPayload({ workspaces: workspacesList });
		stubCurrentAccount({...WORKSPACE_AUTOCOMPLETE_ACCOUNT, workspaces: workspacesList});
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await FormFields.selectSingle('taskable_type', '1'); //Choose second option ticket in dropdown list
		await FormFields.selectSingle('workspace_id', 1);

		await click('[data-test-field-name="workspace_id"] .ember-power-select-multiple-option:last-child .ember-power-select-multiple-remove-btn');
		
		await TcprList.clickApplyFilterBtn(); // Apply filter

		await TcprList.saveAsNewView();

		let multiWorkspacesOption = document.querySelectorAll('[data-test-field-name="visibility"] .form-field')[1];
		await click(multiWorkspacesOption.querySelector('input'));

		await TcprList.viewSaveAsFormSubmitBtn(); // Save as new view

		assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')), 'Created new view in Task list page');
	});
});
