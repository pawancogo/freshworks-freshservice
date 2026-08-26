import moment from 'moment';
import { A } from '@ember/array';
import { module, test, skip} from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, click, find, triggerEvent, waitUntil, waitFor } from '@ember/test-helpers';
import sinon from 'sinon';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubMarketPlaceAdapter } from 'freshservice/tests/lib/stub-mkp';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { TASKS } from 'freshservice/constants/common/tasks';
import { addAgentsAndGroupsIntoWs, mockAgentsGroupsData, TASK_WS_FIELD, wsAccountSetup } from 'freshservice/mirage/helpers/workspace';

import Response from 'ember-cli-mirage/response';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Tasks from 'freshservice/tests/pages/components/module-tickets/tasks';
import TaskPage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/tasks';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

const TEST_USER = {
	scoped_privileges: { 0: ["manage_ticket_tasks", "manage_problem_tasks", "manage_change_tasks"], 1: [], 2: [], 3: [] },
	privileges: ["manage_ticket_tasks", "manage_problem_tasks", "manage_change_tasks"]
}

const MOCK_DATA = {
	newTask: {
		title: "New Mock task",
		description: "description for task",
		ownerId: "1",
		groupId: "1",
		notifyBefore: "2",
		status: "1"
	},
	editTask: {
		title: "Updated Task title"
	}
};

// to reduce the amount of acceptance tests & avoid overall run time of test suite adding the toaster component for checking a use case
async function renderComponent() {
	await render(hbs`
		<UiComponents::CommonModule::Tabs::Tasks
			@model={{this.model}}
			@parentModel={{this.model}}
			@moduleName={{this.moduleName}}
			@permissions={{this.permissions}}
			@additionalOps={{this.additionalOps}}
			@currentTab={{this.currentTab}}
			@chatApiContext={{this.chatApiContext}}
			@updateTabCount={{this.updateTabCount}}
			@page={{this.page}}
		/>
		<UiComponents::AppToaster></UiComponents::AppToaster>`
	);
}

async function getComponentProps(store, config = {}) {
	let moduleName = config.moduleName || 'ticket';
	let model = config.model || await store.findRecord(moduleName, 22);
	model.workspaceId = 2;

	return {
		model,
		moduleName,
		permissions: { tasks: { create: true, edit: true, delete: true, editDependency: true, reorder: true } },
		additionalOps: { closedEntity: false },
		currentTab: 'tasks',
		chatApiContext: null,
		page: moduleName,
		updateTabCount: () => {},
		...config
	}
}

function mockBusinessRuleViolationError(server, endpoint, errorMessage) {
	server.put(endpoint, function () {
		return new Response(
			400,
			{},
			{
				errors: [{
					message: 'Business Rules Violated',
					description: {
						custom_validation: errorMessage
					},
					code: 'violated_business_rules'
				}]
			}
		);
	});
}

function generateChangesList(server) {
	server.createList('entity-task-field', 1, 'withReqForCreateAndClosure')
	server.createList('entity-task-field', 1, 'withReqForClosureOption')//Mark the description field as required for closure
	server.createList('entity-task-field', 3, 'withDefaultValues');
	server.createList('entity-task-field', 1, 'withStatusChoices', 'withStatusChoiceHash'); //status field
	server.createList('entity-task-field', 1, 'withDefaultValues');
	server.createList('entity-task-field', 1, 'withReqForClosureOption'); //Mark the Planned Date field as required for closure
	server.createList('entity-task-field', 4, 'withDefaultValues');
}

module('Integration | Component | ui-components/common-module/tabs/tasks', function(hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupFroalaEditor(hooks);
		setupTranslations(hooks, {
			fs:{
				tickets:{
					tasks:{
						open_or_inprogress : 'Open and In progress tasks',
						status_1: 'Open',
						status_2: 'In progress',
						status_3: 'Completed'
					}
				}
			}
		});

		hooks.beforeEach(async function() {
			this.server.loadFixtures('tickets');
			this.server.loadFixtures('ticketTaskFields');
			this.server.loadFixtures('problemTaskFields');
			this.server.loadFixtures('changeTaskFields');
			this.server.loadFixtures('releaseTaskFields');
			this.server.loadFixtures('problems');
			this.server.loadFixtures('tasks');
			this.moment = this.owner.lookup('service:moment');
			this.moment.setLocale('en');
			this.set('store', this.owner.lookup("service:store"));

			let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);
			stubCurrentAccount(TEST_ESM_ACCOUNT);
			stubCurrentUser(TEST_USER);
		});

		hooks.afterEach(async function() {
			this.moment = null;
			this.store = null;
		});

		test('Should render task tab component for ticket and be able to load more tasks via infinity scroll', async function(assert) {
			generateChangesList(this.server);
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			let existingTasksCount = 4, newTasksAddedCount = 60, expectedCount = existingTasksCount + newTasksAddedCount;
			this.server.createList('task', newTasksAddedCount, { status: 1 });

			await renderComponent();

			assert.dom('[data-test-task-tab]').exists({count: 1}, "Rendered task tab component");
			assert.dom('[data-test-task-header] [data-test-task-filter]').exists({count: 1}, "Has task filter dropdown");

			document.querySelector('#ember-testing-container').scrollTop = 2000
			await waitUntil(() => {
				return TaskPage.list.length === expectedCount;
			}, { timeout: 2000 });

			assert.equal(TaskPage.list.length, expectedCount, 'Tasks count should match');
		});

		test('Should render task tab component for problem', async function(assert) {
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'problem',
				model: await this.store.findRecord('problem', 1)
			}));
			await renderComponent();

			assert.dom('[data-test-task-tab]').exists({count: 1}, "Rendered task tab component");
			assert.dom('[data-test-task-header] [data-test-task-filter]').exists({count: 1}, "Has task filter dropdown");
		});

		test('Should show filters and switch between filters: task sequencing and task custom status enabled', async function (assert) {
			stubCurrentAccount({ temp_features: ['task_custom_status'] });

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();
			const ALL_FILTER_STATUS = this.intl.t(TASKS.TASK_SEQUENCING_FILTERS.TEXT.ALL_FILTER_STATUS).trim();
			const COMPLETED_FILTER_STATUS = this.intl.t(TASKS.TASK_SEQUENCING_FILTERS.TEXT.CLOSED_FILTER_STATUS).trim();
			const UNRESOLVED_FILTER_STATUS = this.intl.t(TASKS.FILTERS_TEXT.DEFAULT_FILTER_STATUS).trim();

			assert.equal(ALL_FILTER_STATUS, TaskPage.selectedFilterText, `Default filter is ${ALL_FILTER_STATUS} as expected`);

			await TaskPage.openTaskFilter();
			assert.equal(TaskPage.filterCount, 3, "After filter trigger clicked, Filter dropdown is open with three filters as expected");
			await TaskPage.openClosedTasks();
			assert.equal(COMPLETED_FILTER_STATUS, TaskPage.selectedFilterText, `Filter switched to ${COMPLETED_FILTER_STATUS} as expected`);
			await TaskPage.openTaskFilter();
			await TaskPage.openUnresolvedTasks();
			assert.equal(UNRESOLVED_FILTER_STATUS, TaskPage.selectedFilterText, `Filter switched to ${UNRESOLVED_FILTER_STATUS} as expected`);
			await TaskPage.openTaskFilter();
			await TaskPage.openAllTasks();
			assert.equal(ALL_FILTER_STATUS, TaskPage.selectedFilterText, `Filter switched to ${ALL_FILTER_STATUS} as expected`);
		});

		test('Should move to open task list when reopened from side modal', async function(assert) {
			let successFlash = spyFlashMessage('success');
			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_ticket_tasks: [0, 1, 2, 3] }} });

			this.server.createList('task', 5, { status: 1 });
			this.server.createList('task', 5, { status: 3 });

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();
			await TaskPage.openTaskFilter();
			await TaskPage.addTask();

			const moment = this.owner.lookup('service:moment');
			const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");

			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await waitFor('.froala-editor-container', { timeout: 1000 });
			await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
			await FormFields.selectSingle("groupId", MOCK_DATA.newTask.groupId);
			await FormFields.selectSingle("ownerId", MOCK_DATA.newTask.ownerId);
			await FormFields.selectSingle("notifyBefore", MOCK_DATA.newTask.notifyBefore);
			await FormFields.calendarSelectSingleDate("dueDate", nextDay);
			await Tasks.newForm.save();
			assert.ok(successFlash.calledOnce);
			await TaskPage.list.objectAt(0).openTask();
			await FormFields.selectBasicDropdown('task-status-menu', 'Open');
			assert.ok(successFlash.calledTwice);
			await FormFields.selectBasicDropdown('task-status-menu', 'Completed');
			assert.ok(successFlash.called);
		});

		test('MKP: Should open task modal via marketplace event', async function(assert) {
			this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');

			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_ticket_tasks: [0, 1, 2, 3] }} });
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			this.interfaceApi.click({options: { id: 'addTask' }}, 'ticket');
			await waitFor('.task-modal');
			assert.ok(TaskPage.modalExists, 'Task modal shown through marketplace event');
		});

		test('Should mark task as complete via keyboard', async function(assert) {
			let successFlash = spyFlashMessage('success');
			generateChangesList(this.server);
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			await renderComponent();
			await click(document.querySelector('[data-test-field-name="status"] .ember-power-select-trigger'));
			await click('[data-option-index="2"]');
			assert.ok(successFlash.calledOnce);
		});

		test('Should throw error when trying to mark task as complete via keyboard', async function(assert) {
			this.server.put("/api/_/changes/:id/tasks/:task_id", () => {
				return new Response(500, {}, {});
			});

			let dangerFlash = spyFlashMessage('danger');
			generateChangesList(this.server);
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			await renderComponent();
			await click(document.querySelector('[data-test-field-name="status"] .ember-power-select-trigger'));
			await click('[data-option-index="2"]');
			assert.ok(dangerFlash.calledOnce);
		});

		test('Should not show Mark task complete button when task sequencing is enabled', async function (assert) {
			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			assert.notOk(TaskPage.list.objectAt(0).markAsCompleteExists);
		});

		test('Should delete task for ticket module', async function(assert) {
			let successFlash = spyFlashMessage('success');

			this.set('updateCount', (actual) => {
				let expected = actual;
				assert.equal(actual, expected, 'Update tab count triggered on delete');
			});

			stubCurrentUser(TEST_USER);
			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const listItemDisplayID = this.element.querySelector('[data-test-task-item-displayid]').innerText;
			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();
			await TaskPage.confirmDelete();

			const newListItemDispID = this.element.querySelector('[data-test-task-item-displayid]').innerText;
			assert.notEqual(listItemDisplayID, newListItemDispID, `Task ${listItemDisplayID} has been deleted and is not present in current filter anymore`);
			assert.ok(successFlash.calledOnce);
		});

		test('BR on Task Delete: Should show error message when backend returns violated_business_rules', async function (assert) {
			assert.expect(1);

			const dangerFlash = spyFlashMessage('danger');
			const expectedMessage = "Business Rules Violated - task can't be deleted";

			await mockAgentsGroupsData.bind(this)();

			stubCurrentAccount({
				features: ['business_rules'],
				temp_features: ['itsm_task_business_rule']
			});

			stubCurrentUser(TEST_USER);

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();

			mockBusinessRuleViolationError(this.server, '/api/_/tickets/:id/tasks/update', expectedMessage);

			await TaskPage.confirmDelete();
			assert.ok(dangerFlash.calledOnceWith(expectedMessage), 'Error message matches BR violation');
		});

		test('Should show "Finish to start dependency" toggle as not enabled for ticket with dependency type 0', async function (assert) {
			// Ticket with tasks_dependency_type: 0
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			assert.false(this.element.querySelector('[data-test-id="data-test-dependency-toggle"] input').checked, 'Finish to start dependency toggle is disabled');
		});

		test('Should show "Finish to start dependency" toggle as enabled for ticket with dependency type 1', async function (assert) {
			// Ticket with tasks_dependency_type: 1
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 18) }));
			await renderComponent();

			assert.true(this.element.querySelector('[data-test-id="data-test-dependency-toggle"] input').checked, 'Finish to start dependency toggle is enabled');
		});

		test('Should enable Finish to Start dependency with warning for a ticket with default dependency on toggle click', async function (assert) {
			let successFlash = spyFlashMessage('success');
			// Ticket with tasks_dependency_type: 0
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			assert.false(this.element.querySelector('[data-test-id="data-test-dependency-toggle"] input').checked);

			assert.notOk(TaskPage.dependencyWarningExists, 'Dependency warning modal not visible before toggle click');
			await TaskPage.dependencyToggle();
			assert.ok(TaskPage.dependencyWarningExists, 'Dependency warning modal shown after toggle click');
			await TaskPage.dependencyWarningConfirm();

			assert.ok(successFlash.calledOnce, 'Finish to Start dependency setting enabled success toaster');
		});

		test('Should disable Finish to Start dependency without warning for a ticket with Finish to Start dependency on toggle click', async function (assert) {
			let successFlash = spyFlashMessage('success');
			// Ticket with tasks_dependency_type: 1
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 18) }));
			await renderComponent();

			assert.true(this.element.querySelector('[data-test-id="data-test-dependency-toggle"] input').checked);
			await TaskPage.dependencyToggle();
			assert.ok(successFlash.calledOnce, 'Finish to Start dependency setting disabled success toaster');
		});

		test('BR on Finish to Start Dependency Update: Should show error message when backend returns violated_business_rules', async function (assert) {
			assert.expect(1);

			const dangerFlash = spyFlashMessage('danger');
			const expectedMessage = "Business Rules Violated - task can't be updated";

			await mockAgentsGroupsData.bind(this)();

			stubCurrentAccount({
				features: ['business_rules'],
				temp_features: ['itsm_task_business_rule']
			});

			stubCurrentUser(TEST_USER);

			// Ticket with tasks_dependency_type: 0
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			await TaskPage.dependencyToggle();

			mockBusinessRuleViolationError(this.server, '/api/_/tickets/:id/tasks/update-dependency', expectedMessage);

			await TaskPage.dependencyWarningConfirm();
			assert.ok(dangerFlash.calledOnceWith(expectedMessage), 'Error message matches BR violation');
		});

		test('Should show stack rank input field with correct value', async function (assert) {
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			assert.equal(this.element.querySelector('.stack-rank input').value, 1, 'Stack Rank input field is shown with correct value');
		});

		test('Should trigger update on "Move to Bottom" action', async function (assert) {
			let successFlash = spyFlashMessage('success');
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			await TaskPage.openTaskActions();
			await TaskPage.moveToBottom();

			assert.ok(successFlash.calledOnce, 'Move to Bottom update success toaster');
		});

		test('Should not show "Move to top" and "Move to Bottom" when there is only one task', async function (assert) {
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			await TaskPage.openTaskActions();
			assert.notOk(TaskPage.moveToTopExists);
			assert.ok(TaskPage.moveToBottomExists);
			await TaskPage.openTaskActions();	// To close dropdown

			while (TaskPage.list.length > 1) {
				// Delete all tasks until only one remains
				await TaskPage.openTaskActions();
				await TaskPage.deleteTask();
				await TaskPage.confirmDelete();
			}

			await TaskPage.openTaskActions();
			assert.notOk(TaskPage.moveToTopExists);
			assert.notOk(TaskPage.moveToBottomExists);
		});

		test('Should add task on clicking "Add a task below" button', async function (assert) {
			let successFlash = spyFlashMessage('success');
			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_ticket_tasks: [0, 1, 2, 3] }} });
			setProperties(this, await getComponentProps(this.store, { moduleName: 'ticket', model: await this.store.findRecord('ticket', 17) }));
			await renderComponent();

			await TaskPage.list.objectAt(0).addTaskBelow();
			assert.ok(TaskPage.modalExists);

			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await waitFor('.froala-editor-container', { timeout: 1000 });
			await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
			await Tasks.newForm.save();
			assert.ok(successFlash.calledOnce);
		});

		test('Should throw error when delete task failed', async function(assert) {
	    this.server.put("/api/_/changes/:id/tasks/update", () => {
	        return new Response(500, {}, {});
	    });

			let dangerFlash = spyFlashMessage('danger');

			stubCurrentUser(TEST_USER);
			generateChangesList(this.server);
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			await renderComponent();

			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();
			await TaskPage.confirmDelete();

			assert.ok(dangerFlash.calledOnce);
		});

		test('Should delete task for change module', async function(assert) {
			let successFlash = spyFlashMessage('success');

			stubCurrentUser(TEST_USER);
			generateChangesList(this.server);
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			await renderComponent();
			const listItemDisplayID = this.element.querySelector('[data-test-task-item-displayid]').innerText;
			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();
			await TaskPage.confirmDelete();

			const newListItemDispID = this.element.querySelector('[data-test-task-item-displayid]').innerText;
			assert.notEqual(listItemDisplayID, newListItemDispID, `Task ${listItemDisplayID} has been deleted and is not present in current filter anymore`);
			assert.ok(successFlash.calledOnce);
		});

		// L2 - https://freshworks.freshrelease.com/ws/FS/tasks/FS-138554
		test('Should not show business agent in task form for PCR module', async function(assert) {
			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_problem_tasks: [0, 1, 2, 3] }} });
			this.server.loadFixtures('agents_groups');
			this.set('agentsGroups', this.owner.lookup("service:agentsGroups"));

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'problem',
				model: await this.store.findRecord('problem', 1)
			}));

			await renderComponent();
			await TaskPage.addTask();
			assert.notOk(await FormFields.checkIfOptionExists('ownerId', 'Agent One'), 'Business agent not shown in agent dropdown in task form for PCR');
		});

		// L2 - https://freshworks.freshrelease.com/ws/FS/tasks/FS-138554
		test('Should show business agent in task form for ticket module', async function(assert) {
			stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
			this.server.loadFixtures('agents_groups');
			this.set('agentsGroups', this.owner.lookup("service:agentsGroups"));

			setProperties(this, await getComponentProps(this.store));

			await renderComponent();
			await TaskPage.addTask();
			assert.ok(await FormFields.checkIfOptionExists('ownerId', 'Agent One'), 'Business agent shown in agent dropdown in task form for ticket module');
		});

		test('Should delete recent created task', async function(assert) {
			let successFlash = spyFlashMessage('success');

			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_ticket_tasks: [0, 1, 2, 3] }} });
			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			await TaskPage.addTask();

			const moment = this.owner.lookup('service:moment');
			const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");

			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
			await FormFields.selectSingle("groupId", MOCK_DATA.newTask.groupId);
			await FormFields.selectSingle("ownerId", MOCK_DATA.newTask.ownerId);
			await FormFields.selectSingle("status", MOCK_DATA.newTask.status);
			await FormFields.selectSingle("notifyBefore", MOCK_DATA.newTask.notifyBefore);
			await FormFields.calendarSelectSingleDate("dueDate", nextDay);
			await Tasks.newForm.save();
			assert.ok(successFlash.calledOnce);
			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();
			await TaskPage.confirmDelete();
			assert.ok(successFlash.calledTwice);
		});

		test('Should show workspace related details in list', async function(assert) {
			this.transformAgentGroup = (agents, groups) => {
				addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
				addAgentsAndGroupsIntoWs(agents, groups, 3, 2, 2);

				addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
			}

			await mockAgentsGroupsData.bind(this)();

			let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

			stubCurrentAccount(TEST_ESM_ACCOUNT);

			this.server.get('/api/_/ticket_task_fields', (schema) => {
				let fields = A([TASK_WS_FIELD ,...schema.db.ticketTaskFields]);

				return {
					ticket_task_fields: fields
				};
			});

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			const wsLogoDataTestSelector = '[data-test-task-item] [data-test-id="ws-logo"]';

			assert.dom(wsLogoDataTestSelector).exists('Workspace logo is rendered in list component');

			const target = find(wsLogoDataTestSelector);

			await triggerEvent(target, 'mouseenter');
			
			const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			assert.ok(tooltipElement, 'Tooltip for the workspace logo is shown on hover');

			// Clear existing tooltips
			const existingTooltips = document.querySelectorAll('[data-tippy-root]');
			existingTooltips.forEach(tooltip => tooltip.remove());

			await triggerEvent(target, 'mouseleave');
			
			const tooltipElementAfterLeave = document.querySelector('[data-tippy-root] .tippy-content');
			assert.notOk(tooltipElementAfterLeave, 'Tooltip for the workspace logo is hidden on mouse leave');
		});

		test('Should do CRUD operations in change module', async function(assert) {
			generateChangesList(this.server);
			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_change_tasks: [0, 1, 2, 3] }} });

			let successFlash = spyFlashMessage('success');

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));
			await renderComponent();

			//Read
			assert.dom('[data-test-task-tab]').exists({count: 1}, "Rendered task tab component");
			assert.dom('[data-test-task-header] [data-test-task-filter]').exists({count: 1}, "Has task filter dropdown");

			//Create
			await TaskPage.addTask();
			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
			await Tasks.newForm.save();

			const getTask = () => {
				let tasks = document.querySelectorAll('[data-test-task-item-title]');
				return tasks[tasks.length - 1];
			}

			assert.ok(successFlash.calledOnce);
			const newTitle = getTask().textContent.trim();
			assert.equal(newTitle, MOCK_DATA.newTask.title, "Task created successfully");

			//Update
			await TaskPage.openTaskActions();
			await TaskPage.editTask();
			await Tasks.newForm.fillTitle(MOCK_DATA.editTask.title)
			await Tasks.newForm.save();

			const updatedTitle = document.querySelector('[data-test-task-item-title]').textContent.trim();
			assert.equal(updatedTitle, MOCK_DATA.editTask.title, "Task updated successfully");

			//Delete
			const listItemDisplayID = this.element.querySelector('[data-test-task-item-displayid]').innerText;

			await TaskPage.openTaskActions();
			await TaskPage.deleteTask();
			await TaskPage.confirmDelete();

			const newListItemDisplayID = this.element.querySelector('[data-test-task-item-displayid]').innerText;
			assert.notEqual(listItemDisplayID, newListItemDisplayID, `Task ${listItemDisplayID} has been deleted and is not present in current filter anymore`);
		});

		test('Should throw error on closure fields when we change the status to complete', async function(assert) {
			generateChangesList(this.server);
			stubCurrentAccount({ temp_features: ['workload_management'] });

			let successFlash = spyFlashMessage('success');
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));

			let startDate = this.moment.moment().format('YYYY-MM-DD');
			await renderComponent();

			await TaskPage.addTask();
			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await FormFields.selectSingle('status', '2', '.task-modal');
			await Tasks.newForm.save();
			assert.notOk(successFlash.calledOnce);

			await waitFor('.froala-editor-container', { timeout: 1000 });
			await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);

			await FormFields.calendarSelectSingleDate('plannedStartDate', startDate);
			await Tasks.newForm.save();

			assert.ok(successFlash.calledOnce);
		});

		test('Search & set the task custom status', async function(assert) {
			generateChangesList(this.server);
			stubCurrentAccount({ temp_features: ['workload_management'] });

			let successFlash = spyFlashMessage('success');
			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', 1)
			}));

			await renderComponent();

			await TaskPage.addTask();
			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
			await Tasks.newForm.save();
			assert.ok(successFlash.calledOnce);

			await TaskPage.list.objectAt(0).openTask();
			await Tasks.newForm.selectStatusDropdown();
			await Tasks.newForm.fillSearchInput('Custom Status 1');

			assert.ok(Tasks.newForm.statusChoiceVisible);
			assert.ok(successFlash.called);
		});

		// This has been failing after BA restriction flag clean up, This has to be revisited
		skip('Show agent choices based on the group selects', async function(assert) {
			stubCurrentUser({ ...TEST_USER, userData: { privileged_workspaces: { manage_ticket_tasks: [0, 1, 2, 3] }} });
			await mockAgentsGroupsData.bind(this)();

			setProperties(this, await getComponentProps(this.store));
			await renderComponent();

			await TaskPage.addTask();
			await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);

			await FormFields.selectSingle('ownerId', '3'); //agent one
			await FormFields.selectSingle('groupId', '1'); //capacity team

			await FormFields.selectSingle('groupId', '2'); //change team
			assert.ok(await FormFields.checkIfOptionExists('ownerId', 't:fs.common.no_agent_in_group:()'), 'No agents found in group');
		});

		test('Should not show tooltip if no planned end date is present', async function (assert) {
			this.server.get('/api/_/changes/:id', ({ db }, { params }) => ({ change: A(db.changes).findBy('id', params.id), ola_paused: false, status: 3 }));

			// remove existing fixture task
			this.server.db.tasks.remove();

			let change = this.server.create('change', { planned_end_date: null });

			this.server.create('task', { taskable_type: 'Itil::Change', due_date: moment().format() });

			generateChangesList(this.server);

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', change.id)
			}));

			await renderComponent();
			assert.notOk(TaskPage.list.objectAt(0).taskWarningTooltip);
		});

		test('Should not show tooltip if task due is before change planned end date due', async function (assert) {
			this.server.get('/api/_/changes/:id', ({ db }, { params }) => ({ change: A(db.changes).findBy('id', params.id) }));

			// remove existing fixture task
			this.server.db.tasks.remove();

			let change = this.server.create('change', { planned_end_date: moment().format() });

			this.server.create('task', { taskable_type: 'Itil::Change', due_date: moment().subtract(7, 'days').format(), ola_paused: false, status: 3 });

			generateChangesList(this.server);

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', change.id)
			}));

			await renderComponent();
			assert.notOk(TaskPage.list.objectAt(0).taskWarningTooltip);
		});

		test('Should show tooltip if task due is after change planned end date due', async function (assert) {
			this.server.get('/api/_/changes/:id', ({ db }, { params }) => ({ change: A(db.changes).findBy('id', params.id) }));

			// remove existing fixture task
			this.server.db.tasks.remove();

			let change = this.server.create('change', { planned_end_date: moment().format() });

			this.server.create('task', { taskable_type: 'Itil::Change', due_date: moment().add(7, 'days').format(), ola_paused: false, status: 3 });

			generateChangesList(this.server);

			setProperties(this, await getComponentProps(this.store, {
				moduleName: 'change',
				model: await this.store.findRecord('change', change.id)
			}));

			await renderComponent();
			assert.ok(TaskPage.list.objectAt(0).taskWarningTooltip);
		});

		test('MSP_ENV: Should show add task button', async function (assert) {
			const ticket = await this.store.findRecord('ticket', 341);
			const workspace = this.store.peekRecord('workspace', ticket.workspace.id);

			if (workspace) {
				workspace.set('state', CLIENT_STATES.active);
			}

			setProperties(this, await getComponentProps(this.store, {
				model: ticket,
				moduleName: 'ticket',
			}));
			await renderComponent();

			assert.dom('[data-test-task-tab]').exists({count: 1}, "Rendered task tab component");
			assert.ok(TaskPage.addTaskButtonExists, "Add task button should not be present");
		});

		test('MSP_ENV: Should show empty state add task button', async function (assert) {
			const ticket = await this.store.findRecord('ticket', 341);
			const workspace = this.store.peekRecord('workspace', ticket.workspace.id);
			let requestHandlerStub = sinon.stub().returns(			{
				"tasks": [],
				"meta": {
					"has_next": false
				}
			});
			this.server.get('/api/_/tickets/:id/tasks', requestHandlerStub);

			if (workspace) {
				workspace.set('state', CLIENT_STATES.active);
			}

			setProperties(this, await getComponentProps(this.store, {
				model: ticket,
				moduleName: 'ticket',
			}));
			await renderComponent();

			assert.dom('[data-test-task-tab]').exists({count: 1}, "Rendered task tab component");
			assert.ok(TaskPage.addTaskButtonExists, "Add task button should not be present");
		});
	}
);
