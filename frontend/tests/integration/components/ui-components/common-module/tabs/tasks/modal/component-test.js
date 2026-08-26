import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirageTracker } from 'freshservice/tests/lib/utils';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";

const TEST_USER = {
	scoped_privileges: { 0: ["manage_ticket_tasks"], 1: [], 2: [], 3: [] },
	privileges: ["manage_ticket_tasks"]
}

async function renderComponent() {
	await render(hbs`
		<UiComponents::CommonModule::Tabs::Tasks
			@model={{this.model}}
			@moduleName={{this.moduleName}}
			@permissions={{this.permissions}}
			@additionalOps={{this.additionalOps}}
			@currentTab={{this.currentTab}}
			@chatApiContext={{this.chatApiContext}}
			@updateTabCount={{this.updateTabCount}}
			@page={{this.page}}
		/>`
	);
}

async function getComponentProps(store, config = {}) {
	return {
		model: await store.findRecord('ticket', 22),
		moduleName: 'ticket',
		permissions: { tasks: { create: true, edit: true, delete: true } },
		additionalOps: { closedEntity: false },
		currentTab: 'tasks',
		chatApiContext: null,
		page: 'ticket',
		updateTabCount: () => {},
		...config
	}
}

module('Integration | Component | ui-components/common-module/tabs/tasks/modal', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('tasks');

		this.set('store', this.owner.lookup("service:store"));
		let model = await this.store.findAll("ticket");
		await this.store.findAll('ticket-task-field');
		this.set('model', model.findBy('id', '22'));
		this.set('noop', () => {});
		this.set('listInstance', {
			deletedTask: {},
			deleteTask: () => {},
			onStatusChange: () => {},
		});
		stubCurrentUser(TEST_USER);
		stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });
	});

	test('should open modal for crud operations', async function (assert) {
		this.set('module', "tickets");
		let modalTask = this.store.peekRecord('task', 219);
		this.set('modalTask', modalTask);
		this.set('modalTaskIndex', 0);
		this.additionalOps = { closedEntity: false };
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		// Add task modal - open & close
		await click('[data-test-add-task-btn]');
		assert.dom('[data-test-task-form="add"]').exists({ count: 1 }, "Task add modal is open on clicking add task");

		await click('[data-test-id="ember-modal-close"]');
		assert.dom('[data-test-task-form="add"]').doesNotExist("Task add modal is closed on clicking close modal");

		// Task show modal - open & close
		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists({ count: 1 }, "Task show modal is open on clicking show task");
		await click('[data-test-id="ember-modal-close"]');
		assert.dom('[data-test-task-show-modal]').doesNotExist("Task show modal is closed on clicking close modal");

		// Edit task modal - open & close
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');
		assert.dom('[data-test-task-form="edit"]').exists({ count: 1 }, "Task edit modal is open on clicking edit task");
		await click('[data-test-id="ember-modal-close"]');
		assert.dom('[data-test-task-form="edit"]').doesNotExist("Task edit modal is closed on clicking close modal");

		// Delete task modal - open & close
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-delete]');
		assert.dom('[data-test-task-delete-modal]').exists({ count: 1 }, "Task delete modal is open on clicking delete task");
		await click('[data-test-id="ember-modal-close"]');
		assert.dom('[data-test-task-delete-modal]').doesNotExist("Task delete modal is closed on clicking close modal");
	});

	test('should load specific task if task not fully loaded', async function(assert) {
		stubCurrentUser(TEST_USER);
		this.set('module', "tickets");
		this.additionalOps = { closedEntity: false };

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		let modalTask;
		modalTask = await this.store.peekRecord('task', 222);
		assert.equal(modalTask.description, "", "Task is partially loaded without group and notify before as undefined and description defaults to empty string");
		let notLoadedTaskShowBtn = this.element.querySelector('[data-test-task-list] > [data-test-task-item]:nth-last-child(2) [data-test-task-show-btn]');
		await click(notLoadedTaskShowBtn);
		const descText = this.element.querySelector('[data-test-id="description"]').textContent.trim();
		modalTask = await this.store.peekRecord('task', 222);
		assert.equal(modalTask.description, descText, "Task is fully loaded and content of description changed");
	});

	test('should load specific task if task does not have valid taskable object', async function(assert) {
		stubCurrentUser(TEST_USER);
		this.set('module', "tickets");
		this.additionalOps = { closedEntity: false };

		setProperties(this, await getComponentProps(this.store, {includeTaskable: true}));
		await renderComponent();

		let modalTask;
		modalTask = await this.store.peekRecord('task', 223);
		let notLoadedTaskShowBtn = this.element.querySelector('[data-test-task-list] > [data-test-task-item]:nth-last-child(1) [data-test-task-show-btn]');
		await click(notLoadedTaskShowBtn);
		const descText = this.element.querySelector('[data-test-id="description"]').textContent.trim();
		modalTask = await this.store.peekRecord('task', 223);
		assert.equal(modalTask.description, descText, "Task is fully loaded and content of description changed");
	});

	test('should open edit and delete actions from show modal', async function (assert) {
		this.set('module', "tickets");
		let modalTask = this.store.peekRecord('task', 219);
		this.set('modalTask', modalTask);
		this.set('modalTaskIndex', 0);
		this.additionalOps = { closedEntity: false };

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Task show modal
		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists({ count: 1 }, "Task show modal is open");

		await click('[data-test-task-show-modal-more-trigger]');
		const nestedEditBtn = this.element.querySelector('[data-test-task-show-modal-more-edit]');
		await click(nestedEditBtn); // Edit button
		assert.dom('[data-test-task-show-modal]').doesNotExist("Task show modal is closed on clicking edit task inside show more options");
		assert.dom('[data-test-task-form="edit"]').exists({ count: 1 }, "Task edit modal is open"); // Edit modal

		await click('[data-test-id="ember-modal-close"]'); // Close edit modal
		assert.dom('[data-test-task-form="edit"]').doesNotExist("Task edit modal opened from show modal is closed on clicking close modal");

		// Task show modal
		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists({ count: 1 }, "Task show modal is open");
		await click('[data-test-task-show-modal-more-trigger]');
		const nestedDelBtn = this.element.querySelector('[data-test-task-show-modal-more-delete]');
		await click(nestedDelBtn); // Delete button
		assert.dom('[data-test-task-show-modal]').doesNotExist("Task show modal is closed on clicking delete task inside show more options");
		assert.dom('[data-test-task-delete-modal]').exists({ count: 1 }, "Task delete modal is open"); // Delete modal
		await click('[data-test-id="modal-cancel"]');
		assert.dom('[data-test-task-delete-modal]').doesNotExist("Task delete modal opened from show modal is closed on clicking cancel modal");
	});

	test('should update status from show modal header', async function(assert) {
		setupMirageTracker(this.server);

		this.set('module', "tickets");
		let modalTask = this.store.peekRecord('task', 219);
		this.set('modalTask', modalTask);
		this.set('modalTaskIndex', 0);
		this.additionalOps = { closedEntity: false };

		let apiHitCount = this.server.pretender.handledRequests.length;

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists({ count: 1 }, "Task show modal is open");
		const currentTaskStatus = this.element.querySelector('[data-test-task-show-modal-status-update-trigger]').textContent.trim();
		await click('[data-test-task-show-modal-status-update-trigger]');

		await click('[data-test-task-show-modal-status="choice-1"]');
		const updatedTaskStatus = this.element.querySelector('[data-test-task-show-modal-status-update-trigger]').textContent.trim();
		let afterSaveApiHitCount = this.server.pretender.handledRequests.length;

		assert.notEqual(currentTaskStatus, updatedTaskStatus, `Task status changed to ${updatedTaskStatus}`);
		assert.notEqual(apiHitCount, afterSaveApiHitCount, "Status update triggered api call when status is different that before");

		await click('[data-test-task-show-modal-status-update-trigger]');
		await click('[data-test-task-show-modal-status="choice-1"]');

		let afterSameStatusSaveApiHitCount = this.server.pretender.handledRequests.length;
		const reUpdatedTaskStatus = this.element.querySelector('[data-test-task-show-modal-status-update-trigger]').textContent.trim();

		assert.ok((reUpdatedTaskStatus === updatedTaskStatus && (afterSaveApiHitCount === afterSameStatusSaveApiHitCount)), `Task status if changed to the same status it doesn't trigger an api call`);
	});

	test('should navigate between tasks from show modal header', async function(assert) {
		this.set('module', "tickets");
		let modalTask = this.store.peekRecord('task', 219);
		this.set('modalTask', modalTask);
		this.set('modalTaskIndex', 0);
		this.additionalOps = { closedEntity: false };

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Task show modal
		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists({ count: 1 }, "Task show modal is open");

		const taskDisplayId = this.element.querySelector('[data-test-task-show-modal-title]').textContent.trim();
		await click('[data-test-id="pageNavNext"]'); // next

		const nextTaskDisplayId = this.element.querySelector('[data-test-task-show-modal-title]').textContent.trim();
		assert.notEqual(taskDisplayId, nextTaskDisplayId, "Navigated to next task");

		await click('[data-test-id="pageNavPrev"]'); // prev
		const prevTaskDisplayId = this.element.querySelector('[data-test-task-show-modal-title]').textContent.trim();
		assert.equal(taskDisplayId, prevTaskDisplayId, "Navigated to the prev task");

		await click('[data-test-id="ember-modal-close"]');
		await click('[data-test-task-list] [data-test-task-item]:first-child [data-test-task-show-btn]');

		const prevTaskBtn = this.element.querySelector('[data-test-id="pageNavPrev"]');
		assert.dom(prevTaskBtn).isDisabled('For first task the prev task navigator button is disabled');

		await click('[data-test-id="ember-modal-close"]');
		await click('[data-test-task-list] [data-test-task-item]:last-child [data-test-task-show-btn]');
		await click('[data-test-id="pageNavPrev"]');
		await click('[data-test-id="pageNavNext"]');

		const nextTaskBtn = this.element.querySelector('[data-test-id="pageNavNext"]');
		assert.dom(nextTaskBtn).isDisabled('For last task the next task navigator button is disabled');
	});

	test('BR on Task Show Modal: Status dropdown, Status field is visible when no business rules are there', async function (assert) {
		assert.expect(3);

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		assert.dom('[data-test-id="task-status-menu"]').exists('Status dropdown is visible when no business rules are present');
		assert.dom('[data-test-id="status"]').exists('Status field is visible when no business rules are present');
	});

	/**
	 * BR:
	 * 	- Condition: Notify Before = Never (value: 0)
	 *  - Action: Hide = [Note, Assign To]
	 *  - form_type: 'edit_form'
	 */
	test('BR on Task Show Modal: Should hide fields based on business rules', async function (assert) {
		assert.expect(4);

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: 0, operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['description', 'owner_id'], property: 'hide' }] }
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		assert.dom('[data-test-id="description"]').doesNotExist('Description is hidden when notify_before is Never');
		assert.dom('[data-test-id="owner_id"]').doesNotExist('Owner is hidden when notify_before is Never');
		assert.dom('[data-test-id="title"]').exists('Title is still visible');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Open (value: 1)
	 *  - Action: Hide = [Title, Group]
	 *  - form_type: 'edit_form'
	 */
	test('BR on Task Show Modal: Should show/hide fields based on business rules when status changes', async function (assert) {
		assert.expect(5);

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '1', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['title', 'group_id'], property: 'hide' }] }
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		assert.dom('[data-test-id="title"]').exists('Title is visible initially');
		assert.dom('[data-test-id="group_id"]').exists('Group field is visible initially');

		await click('[data-test-task-show-modal-status-update-trigger]');
		// choice-1 = Open, choice-2 = In Progress, choice-3 = Completed
		await click('[data-test-task-show-modal-status="choice-1"]');

		assert.dom('[data-test-id="title"]').doesNotExist('Title is hidden after status changed to Open');
		assert.dom('[data-test-id="group_id"]').doesNotExist('Group field is hidden after status changed to Open');

	});

	/**
	 * BR:
	 * 	- Condition: Notify Before = Never (value: 0)
	 *  - Action: Hide = [Status]
	 *  - form_type: 'edit_form'
	 */
	test('BR on Task Show Modal: Should hide status dropdown and status field when business rule hides status', async function (assert) {
		assert.expect(3);

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: 0, operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'hide' }] }
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		assert.dom('[data-test-id="task-status-menu"]').doesNotExist('Status dropdown is hidden by business rule');
		assert.dom('[data-test-id="status"]').doesNotExist('Status field is hidden by business rule');
	});

	/**
	 * BR:
	 * 	- Condition: Group = Empty (group_id is null)
	 *  - Action: Disable = [Status]
	 *  - form_type: 'edit_form'
	 */
	test('BR on Task Show Modal: Should disable status dropdown when business rule disables status', async function (assert) {
		assert.expect(3);

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'group_id', value: null, operator: 'is_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'disable' }] }
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		assert.dom('[data-test-id="status"]').exists('Status field is visible');
		assert.dom('[data-test-id="task-status-menu"] .ember-basic-dropdown-trigger[aria-disabled="true"]').exists('Status dropdown is disabled by business rule');
	});

	test('should display error message when task load fails with 404 Not Found', async function(assert) {
		// Render component
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		
		// Arrange
		const dangerFlashSpy = spyFlashMessage('danger');
		const modalTask = this.store.peekRecord('task', 222);
		this.set('modalTask', modalTask);
		const ticket = await this.store.findRecord('ticket', 22);
		this.server.get(`/api/_/tickets/${ticket.displayId}/tasks/${modalTask.id}`, {}, 404);

		// Act
		let notLoadedTaskShowBtn = this.element.querySelector('[data-test-task-list] > [data-test-task-item]:nth-last-child(2) [data-test-task-show-btn]');
		await click(notLoadedTaskShowBtn);

		// Assert
		assert.ok(dangerFlashSpy.calledWith(this.intl.t('fs.common.modules.tasks.task_not_found')), 'Task not found error message displayed');
		assert.dom('[data-test-task-show-modal]').doesNotExist('Task show modal should not be open on error');
	});

	test('should display error message when task load fails with 403 Forbidden', async function(assert) {
		// Render component
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		
		// Arrange
		const dangerFlashSpy = spyFlashMessage('danger');
		const modalTask = this.store.peekRecord('task', 222);
		this.set('modalTask', modalTask);
		const ticket = await this.store.findRecord('ticket', 22);
		this.server.get(`/api/_/tickets/${ticket.displayId}/tasks/${modalTask.id}`, {}, 403);

		// Act
		let notLoadedTaskShowBtn = this.element.querySelector('[data-test-task-list] > [data-test-task-item]:nth-last-child(2) [data-test-task-show-btn]');
		await click(notLoadedTaskShowBtn);

		// Assert
		assert.ok(dangerFlashSpy.calledWith(this.intl.t('fs.common.modules.tasks.task_not_accessible')), 'Task not accessible error message displayed');
		assert.dom('[data-test-task-show-modal]').doesNotExist('Task show modal should not be open on error');
	});

	/**
	 * BR:
	 * 	- Condition: Notify Before = Never (value: 0)
	 *  - Action: Remove Options = [In Progress] (value: 2) from Status field
	 *  - form_type: 'edit_form'
	 */
	test('BR on Task Show Modal: Should remove status choice from dropdown when business rule removes status option', async function (assert) {
		assert.expect(5);

		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: 0, operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'remove', values: [2] }] }
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-show-btn]');
		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');

		await settled();

		// Verify status dropdown is visible
		assert.dom('[data-test-id="task-status-menu"]').exists('Status dropdown is visible');

		// Open status dropdown
		await click('[data-test-task-show-modal-status-update-trigger]');

		// Verify "In Progress" (choice-2, status id: 2) is removed from dropdown
		assert.dom('[data-test-task-show-modal-status="choice-2"]').doesNotExist('In Progress status option is removed by business rule');

		// Verify other status options are still present
		assert.dom('[data-test-task-show-modal-status="choice-1"]').exists('Open status option is still present');
		assert.dom('[data-test-task-show-modal-status="choice-3"]').exists('Completed status option is still present');
	});

	async function renderTaskListModal(context, { user, task: taskOverrides }) {
		stubCurrentUser(user);
		stubCurrentAccount({ isSingleWsMode: true, isMultiWorkspaceMode: false });

		let task = context.store.push(context.store.normalize('task', {
			id: 999, title: 'Test task', status: 1, human_display_id: 'TSK-999',
			taskable_type: 'Helpdesk::Ticket', is_editable: false, owner_id: 999,
			group_id: null, notify_before: 0, status_name: 'Open', workspace_id: 2,
			agent: {}, group: {}, taskable: { status: { id: 2 } },
			choice_options: { ola_timer: 'true', deleted: 'false' },
			...taskOverrides
		}));
		context.set('testTask', task);
		context.set('taskList', [task]);

		await render(hbs`
			<UiComponents::CommonModule::Tabs::Tasks::Modal
				@moduleName="ticket"
				@currentTask={{this.testTask}}
				@modalAction="show"
				@callback={{this.noop}}
				@parentModel={{this.model}}
				@listInstance={{this.listInstance}}
				@taskList={{this.taskList}}
				@taskListView={{true}}
				@taskIndex={{0}}
				@updateModalTaskIndex={{this.noop}}
			/>
		`);
	}

	test('taskListView: should hide edit controls when agent lacks privilege and does not own task', async function(assert) {
		await renderTaskListModal(this, {
			user: { privileges: [], scoped_privileges: { 0: [] }, userId: 1, groups: [] },
			task: { owner_id: 999, group_id: null }
		});

		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');
		assert.dom('[data-test-task-show-modal-more-trigger]').doesNotExist('More actions button is hidden for unprivileged non-owner');
		assert.dom('[data-test-id="task-status-menu"]').doesNotExist('Status dropdown is hidden for unprivileged non-owner');
	});

	test('taskListView: should show edit controls when agent has manage_ticket_tasks privilege', async function(assert) {
		await renderTaskListModal(this, {
			user: { privileges: ['manage_ticket_tasks'], scoped_privileges: { 0: ['manage_ticket_tasks'] }, userId: 1, groups: [] },
			task: { owner_id: 999, group_id: null, is_editable: true }
		});

		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');
		assert.dom('[data-test-task-show-modal-more-trigger]').exists('More actions button is visible for privileged agent');
		assert.dom('[data-test-id="task-status-menu"]').exists('Status dropdown is visible for privileged agent');
	});

	test('taskListView: should show edit controls when agent owns the task even without privilege', async function(assert) {
		await renderTaskListModal(this, {
			user: { privileges: [], scoped_privileges: { 0: [] }, userId: 1, groups: [] },
			task: { owner_id: 1 }
		});

		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');
		assert.dom('[data-test-task-show-modal-more-trigger]').exists('More actions button is visible for task owner');
		assert.dom('[data-test-id="task-status-menu"]').exists('Status dropdown is visible for task owner');
	});

	test('taskListView: should show edit controls when agent belongs to the task group even without privilege', async function(assert) {
		await renderTaskListModal(this, {
			user: { privileges: [], scoped_privileges: { 0: [] }, userId: 1, groups: [9] },
			task: { owner_id: 999, group_id: 9 }
		});

		assert.dom('[data-test-task-show-modal]').exists('Task show modal is open');
		assert.dom('[data-test-task-show-modal-more-trigger]').exists('More actions button is visible for group member');
		assert.dom('[data-test-id="task-status-menu"]').exists('Status dropdown is visible for group member');
	});
});
