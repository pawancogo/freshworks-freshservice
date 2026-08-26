import { A } from "@ember/array";
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, click, waitFor, fillIn, triggerEvent, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import Response from "ember-cli-mirage/response";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubNativeService } from "freshservice/tests/lib/stub-native-service";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { decodeJWT }  from 'freshservice/tests/helpers/decode-jwt';

import Tasks from 'freshservice/tests/pages/components/module-tickets/tasks';
import TaskPage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/tasks';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { TEMPLATE_TYPES, WORKSPACE_STATES, GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';

import { TASK_WS_FIELD, mockAgentsGroupsData, addAgentsAndGroupsIntoWs, wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { CLIENT_STATES } from "freshservice/constants/clients/common";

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
	},
	errorTask: {
		title: "<script></script>"
	}
};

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
	const model = await store.findRecord('ticket', 22);
	model.workspaceId = 2;
	return {
		model: await store.findRecord('ticket', 22),
		moduleName: 'ticket',
		permissions: { tasks: { create: true, edit: true, delete: true, editDependency: true, reorder: true } },
		additionalOps: { closedEntity: false },
		currentTab: 'tasks',
		chatApiContext: null,
		page: 'ticket',
		updateTabCount: () => {},
		...config
	}
}

function stubTaskFormulaEvaluation(server, moment) {
	server.post('/api/_/ws/:workspaceId/expression-evaluation/evaluate', (_schema, request) => {
		const body = JSON.parse(request.requestBody);
		const operandValues = body.operand_values || {};
		const expr = body.expr;

		const inputText = operandValues.cf_input_text;
		const inputNumA = parseFloat(operandValues.cf_input_num_a);
		const inputNumB = parseFloat(operandValues.cf_input_num_b);
		const inputDate = operandValues.cf_input_date;

		if (expr === "concat('Result: ', {{cf_input_text}})") {
			return { result: inputText ? `Result: ${inputText}` : null };
		}

		if (expr === '({{cf_input_num_a}}/{{cf_input_num_b}})') {
			if (!Number.isFinite(inputNumA) || !Number.isFinite(inputNumB) || inputNumB === 0) {
				return { result: null };
			}
			return { result: inputNumA / inputNumB };
		}

		if (expr === 'if({{cf_input_num_a}}, true, false)') {
			return { result: Number.isFinite(inputNumA) && inputNumA > 0 ? 'true' : 'false' };
		}

		if (expr === 'addDays({{cf_input_date}}, 7)' && inputDate) {
			const next7thDay = moment.moment(inputDate).add(7, "days").format("YYYY-MM-DD");
			return { result: next7thDay };
		}

		if (expr === 'addDays({{cf_input_date}}, 1)' && inputDate) {
			const nextDay = moment.moment(inputDate).add(1, "days").format("YYYY-MM-DD");
			return { result: `${nextDay}T10:00:00` };
		}

		return { result: null };
	});
}

module('Integration | Component | ui-components/common-module/tabs/tasks/form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function() {
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('tasks');
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.moment.setLocale('en');
		await this.store.findAll('ticket-task-field');
		stubCurrentUser({ scoped_privileges: { 0: ["manage_ticket_tasks"], 1: [], 2: [], 3: [] }, privileges: ["manage_ticket_tasks"] });
		stubCurrentAccount();
	});

	test('Should test add form correctly renders with prefill values', async function(assert) {
		await mockAgentsGroupsData.bind(this)();
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');
		assert.ok(Tasks.newForm.exists, "Task add modal is open on clicking add task");
		assert.ok(Tasks.newForm.hasSubmitBtn);
		assert.ok(Tasks.newForm.hasFieldTitle);
		await waitFor('.froala-editor-container', { timeout: 500 });
		assert.ok(Tasks.newForm.hasFieldDescription);
		assert.ok(Tasks.newForm.hasFieldGroupId);
		assert.ok(Tasks.newForm.hasFieldOwnerId);
		assert.ok(Tasks.newForm.hasFieldStatus);
		assert.ok(Tasks.newForm.hasFieldNotifyBefore);
		assert.ok(Tasks.newForm.hasFieldDueDate);
	});

	test('Should render validation errors on submit without data', async function(assert) {
		await mockAgentsGroupsData.bind(this)();
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');
		await Tasks.newForm.save();
		assert.ok(Tasks.newForm.hasErrorTitle);
	});

	test('Should close modal on cancel', async function(assert) {
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await TaskPage.addTask();
		assert.ok(TaskPage.modalExists);
		await TaskPage.cancelBtn();
		assert.notOk(TaskPage.modalExists);
	});

	test('Should create a new task from form with fields', async function(assert) {
		await mockAgentsGroupsData.bind(this)();
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		const successFlash = spyFlashMessage('success');
		const dangerFlash = spyFlashMessage('danger');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');
		await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
		await FormFields.selectSingle("groupId", MOCK_DATA.newTask.groupId);
		await FormFields.selectSingle("ownerId", MOCK_DATA.newTask.ownerId);
		await FormFields.selectSingle("status", MOCK_DATA.newTask.status);
		await FormFields.selectSingle("notifyBefore", MOCK_DATA.newTask.notifyBefore);
		await FormFields.calendarSelectSingleDate("dueDate", nextDay);

		await Tasks.newForm.fillTitle(MOCK_DATA.errorTask.title).save();
		assert.ok(dangerFlash.calledOnce, "Task create fails with proper error message for invalid input");

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await Tasks.newForm.save();

		assert.ok(successFlash.calledOnce, "Task created successfully");
	});

	test('Create form should not show dueDate if task OLA is enabled', async function(assert) {
		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A(schema.db.ticketTaskFields);
			return {
				meta: { ola_enabled: true },
				ticket_task_fields: fields
			};
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');
		//assert
		assert.notOk(Tasks.newForm.hasFieldDueDate, 'due date is hidden');
		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
		await Tasks.newForm.save();
		//assert
		assert.ok(successFlash.calledOnce, 'form saved successfully');
	});

	test('Should load a task and update it', async function(assert) {
		const successFlash = spyFlashMessage('success');

		await mockAgentsGroupsData.bind(this)();

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		await Tasks.newForm.fillTitle(MOCK_DATA.editTask.title).save();
		assert.ok(successFlash.calledOnce, "Task post success with success message");
		const newTitle = this.element.querySelector('[data-test-task-item-title]').textContent.trim();
		assert.equal(newTitle, MOCK_DATA.editTask.title, "Task updated with new updated attributes");
	});

	test('Should Render and Validate Google calendar checkbox in Task Modal', async function (assert) {
		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		stubNativeService(['google_calendar']);

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		assert.ok(Tasks.newForm.hasGoogleCalenderVisible, "Google Calendar Checkbox is visible");

		await click('[data-test-id="gc_checkbox"]');
		assert.equal(document.querySelector('[data-test-id="gc_checkbox"]').checked, false, "Google calendar Checkbox is not checked");

		await click('[data-test-id="gc_checkbox"]');

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);

		await Tasks.newForm.save();

		assert.ok(successFlash.calledOnce);

		let taskItems = document.querySelectorAll('.task-list .task-item');
		let lastCreatedTaskItem = taskItems[taskItems.length - 1];

		await click(lastCreatedTaskItem.querySelector('[data-test-task-item-more-trigger]'));
		await click(lastCreatedTaskItem.querySelector('[data-test-task-item-more-edit]'));

		assert.equal(document.querySelector('[data-test-id="gc_checkbox"]').checked, true, "Google calendar Checkbox is Clicked");
	});

	test('Should render and validate workspace field in form when account has multiple workspaces configured', async function(assert) {
		this.transformAgentGroup = (agents, groups) => {
			addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 3, 3, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
		}

		await mockAgentsGroupsData.bind(this)();

		let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

    const sortedIds = this.server.db.workspaces.map(ws => ws.id);

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: sortedIds
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: [2, 3] } } });

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD ,...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields
			};
		});

		setProperties(this, await getComponentProps(this.store));

		this.set('workspaces', this.owner.lookup("service:workspaces"));
		this.set('model.workspaceId', 2);

		await renderComponent();

		await click('[data-test-add-task-btn]');

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);

		assert.ok(Tasks.newForm.hasFieldWorkspace, 'Workspace field is rendered');

		const workspaceField = await FormFields.getDataForField('workspaceId', true)

		let workspaceObj = this.store.peekRecord('workspace', this.model.workspaceId);

		assert.equal(workspaceField.selected.slice(3), workspaceObj?.name, 'Should have parent workspace id prefilled in the form');

		const groupField = await FormFields.getDataForField('groupId', true);
		let workspaceGroupsById = this.agentsGroups.getGroupObjectsByWorkspace(this.model.workspaceId)

		let groupChoices = groupField.options.filter(option => (option !== '--' && workspaceGroupsById.some(wsGroup => wsGroup.name === option)));

		assert.equal(groupChoices?.length, workspaceGroupsById?.length, 'Should show only groups belong to the selected workspace');

		const agentField = await FormFields.getDataForField('ownerId', true);
		let workspaceAgentsById = this.agentsGroups.getAgentObjectsByWorkspace(this.model.workspaceId)

		let agentChoices = agentField.options.filter(option => (option !== '--' && workspaceAgentsById.some(wsAgent => wsAgent.displayName === option)));

		assert.equal(agentChoices?.length, workspaceAgentsById?.length, 'Should show only agents belong to the selected workspace');

		await FormFields.selectSingle('groupId', '1');

		const updatedAgentField = await FormFields.getDataForField('ownerId', true);
		let updatedAgentChoices = updatedAgentField.options.filter(option => (option !== '--' && workspaceAgentsById.some(wsAgent => wsAgent.displayName === option)));

		assert.notEqual(agentChoices?.length, updatedAgentChoices?.length, "Should show only agents belong to the selected group of selected workspace");

		await FormFields.selectSingle('workspaceId', '1');
		const updatedWsGroupField = await FormFields.getDataForField('groupId', true);
		const updatedWsAgentField = await FormFields.getDataForField('ownerId', true);

		assert.ok((updatedWsGroupField.selected === null && updatedWsAgentField.selected === null), 'When workspace field changes should set groupField and agentField values to null');

		let updatedWsGroupsById = this.agentsGroups.getGroupObjectsByWorkspace('3')

		let updatedWsGroupChoices = updatedWsGroupField.options.filter(option => (option !== '--' && updatedWsGroupsById.some(wsGroup => wsGroup.name === option) && !groupChoices.includes(option)));

		assert.equal(updatedWsGroupChoices?.length, updatedWsGroupsById?.length, 'Should show only groups belong to the selected workspace and does not contain any groups from previous workspace');
	});

	test('Should load WLM fields in task form if feature is enabled and create task using those fields', async function(assert) {
		stubCurrentAccount({ features: ['workload_management'] });

		const successFlash = spyFlashMessage('success');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		let startDate = this.moment.moment().format('YYYY-MM-DD');
		let dueDate = this.moment.moment().add(1, 'days').format('YYYY-MM-DD');

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await fillIn('[name="task[plannedEffort]"]', 10);
		await FormFields.calendarSelectSingleDate('plannedStartDate', startDate);
		await FormFields.calendarSelectSingleDate('plannedEndDate', dueDate);
		await Tasks.newForm.save();

		assert.ok(successFlash.calledOnce);
	});

	test('Should restrict BA being assigned to IT workspace tasks', async function (assert) {

		let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

		const workspaces = await this.store.findAll('workspace');
		const itWorkspace = workspaces.find((ws) => ws.templateType === TEMPLATE_TYPES.it);

		this.transformAgentGroup = (agents, groups) => {
			addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 3, 3, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
			addAgentsAndGroupsIntoWs(agents, groups, 2, 0, itWorkspace.id);
		};

		await mockAgentsGroupsData.bind(this)();

		const sortedIds = this.server.db.workspaces.map(ws => ws.id);

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: sortedIds
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: [itWorkspace.id, 3] } } });

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD, ...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields,
			};
		});

		setProperties(this, await getComponentProps(this.store));
		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('model.workspaceId', itWorkspace.id);

		await renderComponent();
		await click('[data-test-add-task-btn]');

		let agentField = await FormFields.getDataForField('ownerId', true);
		let workspaceAgentsById = this.agentsGroups.getAgentObjectsByWorkspace(
			this.model.workspaceId
		);

		let countOfBA = workspaceAgentsById.filter(
			(agent) => agent.businessAgent
		).length;

		assert.ok(countOfBA > 0, 'We have BA agents in the workspace');
		assert.equal(
			this.workspaces.getWorkspaceObjectById(itWorkspace.id).templateType,
			TEMPLATE_TYPES.it,
			'Workspace is IT workspace'
		);
		// subtracting 1 is for the default -- option, eg: [--, Agent 1, Agent 2]
		assert.equal(
			workspaceAgentsById.length - countOfBA,
			agentField.options.length - 1,
			'Shows only non BA agents for IT Workspace when flag is enabled'
		);
	});

	test('Should not restrict BA being assigned to non IT workspace tasks', async function (assert) {
		setProperties(this, await getComponentProps(this.store));
		const nonItWorkspace = this.server.create('workspace', {
			template_type: TEMPLATE_TYPES.hr,
		});
		this.transformAgentGroup = (agents, groups) => {
			addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 3, 3, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
			addAgentsAndGroupsIntoWs(agents, groups, 2, 0, nonItWorkspace.id);
		};
		await mockAgentsGroupsData.bind(this)();

		let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
      ...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds
    });

	stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: [ nonItWorkspace.id ] } }});
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD, ...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields,
			};
		});

		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('model.workspaceId', nonItWorkspace.id);

		await renderComponent();
		await click('[data-test-add-task-btn]');

		let agentField = await FormFields.getDataForField('ownerId', true);
		let workspaceAgentsById = this.agentsGroups.getAgentObjectsByWorkspace(
			this.model.workspaceId
		);

		let countOfBA = workspaceAgentsById.filter(
			(agent) => agent.businessAgent
		).length;

		assert.ok(countOfBA > 0, 'We have BA agents in the workspace');
		assert.notEqual(
			this.workspaces.getWorkspaceObjectById(nonItWorkspace.id).templateType,
			TEMPLATE_TYPES.it,
			'Workspace is not IT Workspace'
		);
		assert.equal(
			workspaceAgentsById.length,
			agentField.options.length - 1,
			'Should show all agents for non IT Workspace when flag is enabled'
		);
	});

	test('Should restrict BA being assigned to IT workspace task in single workspace account', async function (assert) {
		setProperties(this, await getComponentProps(this.store));

		const itWorkspace = this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: agentsGroups['agents'], template_type: TEMPLATE_TYPES.it });
		this.server.create('workspace', 'asGlobalWs', 'asNonDeletable', {agents: agentsGroups['agents']});

		this.store.pushPayload({'workspaces': this.server.db.workspaces});
		this.transformAgentGroup = (agents, groups) => {
			addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 3, 3, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
			addAgentsAndGroupsIntoWs(agents, groups, 2, 0, itWorkspace.id);
		};
		await mockAgentsGroupsData.bind(this)();

		stubCurrentAccount({
			isMultiWorkspaceMode: false,
			isSingleWsMode: true,
			workspaces: this.server.db.workspaces,
			primaryWorkspaceTemplateType: TEMPLATE_TYPES.it
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: [ itWorkspace.id ] } }});

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD, ...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields,
			};
		});

		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('model.workspaceId', itWorkspace.id);

		await renderComponent();
		await click('[data-test-add-task-btn]');

		let agentField = await FormFields.getDataForField('ownerId', true);
		let agents = this.store.peekAll('agent').toArray().sortBy('name').filter((agent) => !agent.deleted);

		let countOfBA = agents.filter(
			(agent) => agent.businessAgent
		).length;

		assert.ok(countOfBA > 0, 'We have BA agents in the workspace');
		assert.equal(
			this.workspaces.getWorkspaceObjectById(itWorkspace.id).templateType,
			TEMPLATE_TYPES.it,
			'Workspace is IT Workspace'
		);
		assert.equal(
			agentField.options.length - 1,
			agents.length - countOfBA,
			'Should not show BA agents for IT workspace in single workspace account'
		);

		// remove flag
		stubCurrentAccount({
			isMultiWorkspaceMode: false,
			isSingleWsMode: true,
			temp_features: [],
			workspaces: this.server.db.workspaces
		});

		await mockAgentsGroupsData.bind(this)();

		await renderComponent();
		await click('[data-test-add-task-btn]');

		agentField = await FormFields.getDataForField('ownerId', true);
		agents = this.store.peekAll('agent').toArray().sortBy('name').filter((agent) => !agent.deleted);

		countOfBA = countOfBA = agents.filter(
			(agent) => agent.businessAgent
		).length;

		assert.ok(countOfBA > 0, 'We have BA agents in the workspace');
		assert.equal(
			agentField.options.length - 1,
			agents.length,
			'Should show all agents for IT Workspace when flag is disabled in single workspace account'
		);
	});

	// Market place test cases
	test('Should publish taskAdded event with created task', async function(assert) {
		stubCurrentAccount({ accountData: {} });

		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');

		marketplaceAdapter.isMarketplaceScriptInitialized = true;

		let sinon = getSinonContext();
		let mkpPublishSpy = sinon.spy(marketplaceAdapter, 'publishEvent');

		await mockAgentsGroupsData.bind(this)();
		const moment = this.owner.lookup('service:moment');
		const nextDay = moment.moment(new Date()).add(1, 'days').format('YYYY-MM-DD');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Add Task
		await click('[data-test-add-task-btn]');
		await Tasks.newForm.fillDescription(MOCK_DATA.newTask.description);
		await FormFields.selectSingle('groupId', MOCK_DATA.newTask.groupId);
		await FormFields.selectSingle('ownerId', MOCK_DATA.newTask.ownerId);
		await FormFields.selectSingle('status', MOCK_DATA.newTask.status);
		await FormFields.selectSingle('notifyBefore', MOCK_DATA.newTask.notifyBefore);
		await FormFields.calendarSelectSingleDate('dueDate', nextDay);

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);

		await Tasks.newForm.save();

		assert.ok(mkpPublishSpy.calledOnce, 'TaskAdded event has emitted Successfully');
		assert.equal(mkpPublishSpy.getCalls(0)[0].args[0].type, 'ticket.taskAdded', 'Event type is taskAdded');


		// Edit Task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		await Tasks.newForm.fillTitle(MOCK_DATA.editTask.title).save();
		assert.ok(mkpPublishSpy.calledTwice, 'taskUpdated event has emitted Successfully');
		assert.equal(mkpPublishSpy.getCalls(0)[1].args[0].type, 'ticket.taskUpdated', 'Event type is taskUpdated');

		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should disable task edit actions when disabled from marketplace', async function(assert) {
		stubCurrentAccount({ accountData: {} });

		let assertTaskActions = async (taskIds, isEnable) => {
			const count = isEnable ? 0: 1;
			const action = isEnable ? 'enabled' : 'disabled';

			for (const taskId of taskIds) {
				// Task List Edit Actions
				assert.dom(`#task-${taskId} .status-dropdown .ember-basic-dropdown-trigger[aria-disabled="true"]`).exists({count: count}, `Status dropdown is ${action} for task ${taskId}`);
				assert.dom(`#task-${taskId} .stack-rank input:disabled`).exists({count: count}, `Stack rank is ${action} for task ${taskId}`);
				assert.dom(`#task-${taskId} .task-option-menu .ember-basic-dropdown-trigger[aria-disabled="true"]`).exists({count: count}, `Edit dropdown is ${action} for task ${taskId}`);

				// Open Task Show Modal
				await click(`#task-${taskId} [data-test-task-show-btn]`);

				// Task Show Modal Edit actions
				assert.dom('.ember-modal-header .task-status-menu .ember-basic-dropdown-trigger[aria-disabled="true"]').exists({count: count}, `Status dropdown is ${action} for task ${taskId} from show Modal`);
				assert.dom('.ember-modal-header .task-option-menu .ember-basic-dropdown-trigger[aria-disabled="true"]').exists({count: count}, `Status dropdown is ${action} for task ${taskId} from show Modal`);

				// Close Show Modal
				await click('[data-test-id=ember-modal-close]');
			}
		}

		const marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
		marketplaceAdapter.triggerAction('ticket', 'disable', {field: 'task', fieldValue: {task_ids:[220]}}); // Disable Task 220 before tasks are rendered itself

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await assertTaskActions([220], false); // Task-220 is disabled on load itself(Before Tasks rendered)

		// Disable Task-222 after tasks are rendered
		marketplaceAdapter.triggerAction('ticket', 'disable', {field: 'task', fieldValue: {task_ids:[222]}});
		await settled();

		await assertTaskActions([220, 222], false);

		// Enable Task-220
		marketplaceAdapter.triggerAction('ticket', 'enable', {field: 'task', fieldValue: {task_ids:[220]}});
		await settled();

		await assertTaskActions([220], true);
		await assertTaskActions([222], false);

		this.owner.destroy('service:marketplaceAdapter');
	});

	test('Should have correct workspace order in add form', async function(assert) {
		const TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);
		const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: sortedIds
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: sortedIds.map(ws_id => +ws_id) } }});
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD ,...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields
			};
		});
		setProperties(this, await getComponentProps(this.store));
		this.set('workspaces', this.owner.lookup("service:workspaces"));
		await renderComponent();
		const firstWs = this.server.db.workspaces.find(sortedIds[0]);
		const lastWs = this.server.db.workspaces.find(sortedIds[sortedIds.length -1]);
		await click('[data-test-add-task-btn]');
		await settled;
		await Tasks.newForm.workspaceDropdownTrigger();
		assert.equal(Tasks.newForm.workspaceDropdownOptions[0].text, firstWs.name);
		assert.equal(Tasks.newForm.workspaceDropdownOptions[9].text, lastWs.name);
	});

	test('Should render only the privileged draft workspaces in add form', async function(assert) {
		const TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);
		const allWorkspaces = this.server.db.workspaces.filter(ws => ws.state !== WORKSPACE_STATES.ARCHIVED && ws.state !== WORKSPACE_STATES.DRAFT && parseInt(ws.id) !== parseInt(GLOBAL_WORKSPACE_DISPLAY_ID));
		allWorkspaces[0].state = WORKSPACE_STATES.DRAFT
		const privileged_ws_ids = [ ...allWorkspaces.map(ws => ws.id) ]
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: privileged_ws_ids }}});
		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: privileged_ws_ids
		});
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD ,...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields
			};
		});
		setProperties(this, await getComponentProps(this.store));
		this.set('workspaces', this.owner.lookup("service:workspaces"));
		await renderComponent();
		await click('[data-test-add-task-btn]');
		await settled;
		await Tasks.newForm.workspaceDropdownTrigger();
		assert.equal(Tasks.newForm.workspaceDropdownOptions.length, privileged_ws_ids.length);
	});

	/**
	 * BR:
	 * 	- Condition: Status = In Progress (value: 2)
	 *  - Action: Hide = [Assign To], Disable = [Notify Before]
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR hides the default fields in parent Add Task panel
	 *  - Verify Task BR disables the default fields in parent Add Task panel
	 *  - Verify task field hide action is auto reversed when condition not matched
	 *  - Verify task field disable action is auto reversed when condition not matched
	 */
	test('BR on Task New Form: Should hide and disable fields when condition matches', async function(assert) {
		assert.expect(6);

		await mockAgentsGroupsData.bind(this)();

		// Create BR targeting Task fields
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'hide' }, { name: ['notify_before'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');
		
		assert.ok(Tasks.newForm.hasFieldOwnerId, 'Assign To field is initially visible');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before field is initially enabled');

		// Set status to "In Progress" (option index: 1, backend value: 2) to trigger BR
		await Tasks.newForm.selectStatus('1');
		await settled();

		assert.notOk(Tasks.newForm.hasFieldOwnerId, 'Assign To field is hidden via hide action');
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before field is disabled via disable action');

		// Set status to "Open" (option index: 0, backend value: 1) to reverse BR
		await Tasks.newForm.selectStatus('0');
		await settled();

		assert.ok(Tasks.newForm.hasFieldOwnerId, 'Assign To field is visible after reversal');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before field is enabled after reversal');
	});

	/**
	 * BR:
	 * 	- Condition: Status = In Progress (value: 2)
	 *  - Action: Hide = [Title], Unmandate = [Title]
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR hides and non‑mandates the same default field in parent Add Task panel
	 */
	test('BR on Task New Form: Should hide and unmandate same field allowing form submission', async function(assert) {
		assert.expect(4);

		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		// Create BR that hides AND unmandates the same field (Title - which is mandated by default)
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['title'], property: 'hide' }, { name: ['title'], property: 'unmandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		assert.ok(Tasks.newForm.hasFieldTitle, 'Title field is initially visible');

		// Set status to "In Progress" (option index: 1, backend value: 2) to trigger BR
		await Tasks.newForm.selectStatus('1');
		await settled();

		assert.notOk(Tasks.newForm.hasFieldTitle, 'Title field is hidden via hide action');

		// Submit without filling Title - should succeed since Title is hidden and unmandated
		await Tasks.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce, 'Task saved successfully without filling hidden/unmandated Title field');
		assert.notOk(Tasks.newForm.exists, 'Form modal closed after successful submission');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Completed (value: 3)
	 *  - Action: Mandate = [Assign To]
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR mandates the default fields in parent Add Task panel
	 *  - Verify task field mandate action is auto reversed when condition not matched
	 */
	test('BR on Task New Form: Should validate mandated field and allow save after reversing condition', async function(assert) {
		assert.expect(6);

		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'mandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		assert.notOk(Tasks.newForm.ownerIdField.isRequired, 'Assign To field is initially not required');

		// Set status to "Completed" to trigger mandate action
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		assert.ok(Tasks.newForm.ownerIdField.isRequired, 'Assign To field is mandated via mandate action');

		// Try to submit without filling mandated Assign To field
		await Tasks.newForm.fillTitle('Test Task');
		await Tasks.newForm.save();
		await settled();

		assert.ok(Tasks.newForm.ownerIdField.hasError, 'Assign To field shows validation error');
		assert.notOk(successFlash.calledOnce, 'Form submission is blocked due to validation error');

		// Reverse BR by setting status to "Open"
		await Tasks.newForm.selectStatus('0'); // index 0 = Open (value 1)
		await settled();

		assert.notOk(Tasks.newForm.ownerIdField.isRequired, 'Assign To field is not required after reversal');

		// Try to save without Assign To - should succeed now
		await Tasks.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce, 'Task saved successfully after reversing BR');
	});

	/**
	 * BR:
	 * 	- Condition: Notify Before = 2 Hours (value: 7200)
	 *  - Action: Mandate = [Group]
	 *  - form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR mandates the default fields in Edit Task panel
	 *  - Verify task field mandate action is auto reversed when condition not matched
	 */
	test('BR on Task Edit Form: Should validate mandated field and allow save after reversing condition', async function(assert) {
		assert.expect(6);

		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		// Create BR targeting Task edit form
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'mandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		assert.notOk(Tasks.newForm.groupIdField.isRequired, 'Group field is initially not required');

		// Set notify_before to "2 Hours"
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		assert.ok(Tasks.newForm.groupIdField.isRequired, 'Group field is mandated via mandate action');

		// Try to submit without filling mandated group field
		await Tasks.newForm.save();
		await settled();

		assert.ok(Tasks.newForm.groupIdField.hasError, 'Group field shows validation error');
		assert.notOk(successFlash.calledOnce, 'Form submission is blocked due to validation error');

		// Reverse BR by setting notify_before to "Never"
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotifyNever();
		await settled();

		assert.notOk(Tasks.newForm.groupIdField.isRequired, 'Group field is not required after reversal');

		// Try to save without group - should succeed now
		await Tasks.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce, 'Task saved successfully after reversing BR');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Completed (value: 3)
	 *  - Action: Mandate = [Description]
	 *  - form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR mandates the default fields in Edit Task panel
	 *  - Verify Task BR condition Dropdown is on default Status in Edit Task panel
	 */
	test('BR on Task Edit Form: Should validate mandated field and allow save after filling it', async function(assert) {
		assert.expect(4);

		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		// Create BR targeting Task edit form
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['description'], property: 'mandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		// Clear description (it's pre-filled from fixture)
		await Tasks.newForm.fillDescription('');
		await settled();

		assert.notOk(Tasks.newForm.descriptionField.isRequired, 'Description field is initially not required');

		// Set status to "Completed" (option index: 2, backend value: 3) to trigger BR
		await Tasks.newForm.selectStatus('2');
		await settled();

		assert.ok(Tasks.newForm.descriptionField.isRequired, 'Description field is mandated via mandate action');

		// Try to submit without filling mandated description field
		await Tasks.newForm.save();
		await settled();

		assert.ok(Tasks.newForm.descriptionField.hasError, 'Description field shows validation error');

		// Fill description and submit successfully
		await Tasks.newForm.fillDescription('Task completed with notes');
		await Tasks.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce, 'Task saved successfully after filling mandated description');
	});

	/**
	 * BR 1: Condition: Status is "Completed" (value: 3) → Action: Disable [Group]
	 * BR 2: Condition: Status is "In Progress" (value: 2) → Action: Disable [Notify Before]
	 * form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Dropdown is on default Status in Edit Task panel
	 *  - Verify Task BR disables the default fields in Edit Task panel
	 */
	test('BR on Task Edit Form: Dropdown is condition on Status', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Status is "Completed" (value: 3) → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: Status is "In Progress" (value: 2) → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		// Change Status to Completed: BR1 matches
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled when Status is Completed');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before enabled when Status is Completed');

		// Change Status to In Progress: BR2 matches
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled when Status is In Progress');
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled when Status is In Progress');
	});

	/**
	 * BR: Condition: Status is_not "Completed" (value: 3) → Action: Disable [Group]
	 * form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Dropdown is not on default Status in Edit Task panel
	 */
	test('BR on Task Edit Form: Dropdown is_not condition on Status', async function (assert) {
		assert.expect(2);

		await mockAgentsGroupsData.bind(this)();

		// BR: Status is_not "Completed" (value: 3) → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is_not', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		// Change Status to In Progress: "is_not Completed" matches → Group disabled
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled when Status is not Completed');

		// Change Status to Completed: "is_not Completed" fails → Group enabled
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled when Status is Completed');
	});

	/**
	 * BR 1: Condition: Group is_empty → Action: Disable [Notify Before]
	 * BR 2: Condition: Group is_not_empty → Action: Disable [Owner]
	 * form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Dropdown is empty on default Group in Edit Task panel
	 *  - Verify Task BR condition Dropdown is not empty on default Group in Edit Task panel
	 */
	test('BR on Task Edit Form: Dropdown is_empty and is_not_empty conditions on Group', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Group is_empty → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'group_id', value: null, operator: 'is_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		// BR 2: Group is_not_empty → Disable Owner
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'group_id', value: null, operator: 'is_not_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task (Group is empty by default)
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		// Initially Group is empty: is_empty matches, is_not_empty fails
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled when Group is empty');
		assert.notEqual(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner enabled when Group is empty');

		// Set Group: is_empty fails, is_not_empty matches
		await Tasks.newForm.selectGroup('Hardware Team');
		await settled();

		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before enabled when Group is not empty');
		assert.equal(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner disabled when Group is not empty');
	});

	/**
	 * BR 1: Condition: Notify Before = 2 Hours (value: 7200) → Action: Hide [Group]
	 * BR 2: Condition: Title contains "urgent" → Action: Remove [In Progress] from Status dropdown
	 * form_type: 'edit_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR hides the default fields in Edit Task panel
	 *  - Verify Task BR removes options for default dropdown fields in Edit Task panel
	 */
	test('BR on Task Edit Form: Hide field and remove dropdown options', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Notify Before = 2 Hours (value: 7200) → Hide Group
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'hide' }] }
		});

		// BR 2: Title contains "urgent" → Remove "In Progress" option from Status
		this.server.create('business-rule', 'forTicketTaskModule', 'forEditForm', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'urgent', operator: 'contains', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'remove', values: [2] }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open edit form for existing task
		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		// Initial: Notify Before = Never, Title doesn't contain "urgent" → No BR matches
		assert.ok(Tasks.newForm.hasFieldGroupId, 'Group field is visible initially');

		// Change Notify Before to 2 Hours → BR1 matches → Group hidden
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		assert.notOk(Tasks.newForm.hasFieldGroupId, 'Group field is hidden when Notify Before = 2 Hours');

		// Change Title to contain "urgent" → BR2 matches → "In Progress" removed from Status
		await Tasks.newForm.fillTitle('This is urgent task');
		await settled();

		assert.notOk(Tasks.newForm.hasFieldGroupId, 'Group field still hidden (BR1 still matches)');
		assert.notOk(await Tasks.newForm.checkIfStatusOptionExists('In Progress'), 'In Progress option is removed when Title contains "urgent"');
	});

	/**
	 * BR 1: Condition: cf_custom_paragraph contains "test" → Action: Disable [Group]
	 * BR 2: Condition: cf_custom_paragraph is_empty → Action: Disable [Notify Before]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Paragraph contains on custom paragraph field in parent Add Task panel
	 *  - Verify Task BR condition Paragraph is empty on custom paragraph field in parent Add Task panel
	 */
	test('BR on Task New Form: Custom paragraph field conditions - contains and is_empty', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// Add custom paragraph field to task fields
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([
				...schema.db.ticketTaskFields,
				{
					id: "cf-para-001",
					name: "cf_custom_paragraph",
					default: false,
					position: 14,
					deleted: false,
					required: false,
					visible: true,
					label: "Custom Paragraph",
					type: 1008,
					dom_type: "paragraph",
					field_options: { required_for_create: "false", required_for_closure: "false" },
					choices: [],
					choices_hash: {}
				}
			]);
			return { ticket_task_fields: fields };
		});

		// BR 1: cf_custom_paragraph contains "test" → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'customField.cf_custom_paragraph', value: 'test', operator: 'contains', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: cf_custom_paragraph is_empty → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'customField.cf_custom_paragraph', value: null, operator: 'is_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initially: cf_custom_paragraph is empty → is_empty matches, contains fails
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled when custom paragraph is empty');
		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled when custom paragraph is empty');

		// Fill custom paragraph with "testing" → is_empty fails, contains matches
		await Tasks.newForm.fillCustomParagraph('testing');
		await settled();

		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before enabled when custom paragraph is not empty');
		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled when custom paragraph contains "test"');
	});

	/**
	 * BR 1: Condition: Status = In Progress (value: 2) → Action: Hide [cf_custom_dropdown]
	 * BR 2: Condition: Status = Completed (value: 3) → Action: Disable [cf_custom_dropdown]
	 * form_type: 'new_form'
	 * 
	 * Uses cf_custom_dropdown from fixture
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR hides the custom fields in parent Add Task panel
	 *  - Verify Task BR disables the custom fields in parent Add Task panel
	 */
	test('BR on Task New Form: Custom dropdown field actions - hide and disable', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// Add custom dropdown field to task fields
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([
				...schema.db.ticketTaskFields,
				{
					id: "cf-dropdown-001",
					name: "cf_custom_dropdown",
					default: false,
					position: 15,
					deleted: false,
					required: false,
					visible: true,
					label: "Custom Dropdown",
					type: 1003,
					dom_type: "dropdown",
					field_options: { required_for_create: "false", required_for_closure: "false" },
					choices: [
						{ id: "1", value: "Option 1", position: 1 },
						{ id: "2", value: "Option 2", position: 2 },
						{ id: "3", value: "Option 3", position: 3 }
					],
					choices_hash: { "1": "Option 1", "2": "Option 2", "3": "Option 3" }
				}
			]);
			return { ticket_task_fields: fields };
		});

		// BR 1: Status = In Progress (2) → Hide cf_custom_dropdown
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['customField.cf_custom_dropdown'], property: 'hide' }] }
		});

		// BR 2: Status = Completed (3) → Disable cf_custom_dropdown
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['customField.cf_custom_dropdown'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initial: Status = Open → No BR matches → cf_custom_dropdown visible, enabled
		assert.ok(Tasks.newForm.hasFieldCustomDropdown, 'Custom dropdown is visible initially');

		// Change to In Progress → BR1 matches → cf_custom_dropdown hidden
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		assert.notOk(Tasks.newForm.hasFieldCustomDropdown, 'Custom dropdown is hidden when Status = In Progress');

		// Change to Completed → BR2 matches → cf_custom_dropdown visible, disabled
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		assert.ok(Tasks.newForm.hasFieldCustomDropdown, 'Custom dropdown is visible when Status = Completed');
		assert.ok(Tasks.newForm.customDropdownField.isDisabled, 'Custom dropdown is disabled when Status = Completed');
	});

	/**
	 * BR: Condition: Status = In Progress (value: 2) → Action: Mandate [cf_custom_text]
	 * form_type: 'new_form'
	 * 
	 * Tests mandate action and reversal (unmandate when condition no longer matches)
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR mandates the custom fields in parent Add Task panel
	 */
	test('BR on Task New Form: Custom text field action - mandate with reversal', async function (assert) {
		assert.expect(5);

		await mockAgentsGroupsData.bind(this)();

		// Add custom text field to task fields
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([
				...schema.db.ticketTaskFields,
				{
					id: "cf-text-001",
					name: "cf_custom_text",
					default: false,
					position: 15,
					deleted: false,
					required: false,
					visible: true,
					label: "Custom Text",
					type: 1001,
					dom_type: "text",
					field_options: { required_for_create: "false", required_for_closure: "false" },
					choices: [],
					choices_hash: {}
				}
			]);
			return { ticket_task_fields: fields };
		});

		// BR: Status = In Progress (2) → Mandate cf_custom_text
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['customField.cf_custom_text'], property: 'mandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initial: Status = Open → BR not matched → cf_custom_text not required
		assert.notOk(Tasks.newForm.customTextField.isRequired, 'Custom text is not required initially');

		// Change to In Progress → BR matches → cf_custom_text required
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		assert.ok(Tasks.newForm.customTextField.isRequired, 'Custom text is required when Status = In Progress');

		// Try to save without filling required custom text → should show validation error
		await Tasks.newForm.fillTitle('Test Task');
		await Tasks.newForm.save();
		await settled();

		assert.ok(Tasks.newForm.customTextField.hasError, 'Custom text shows validation error when required but empty');

		// Change back to Open → BR reverses → cf_custom_text not required
		await Tasks.newForm.selectStatus('0'); // index 0 = Open (value 1)
		await settled();

		assert.notOk(Tasks.newForm.customTextField.isRequired, 'Custom text is not required when Status = Open (reversal)');

		// Try to save - should succeed now
		await Tasks.newForm.save();
		await settled();

		assert.notOk(Tasks.newForm.customTextField.hasError, 'Custom text has no validation error after reversal and save');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Completed (value: 3)
	 *  - Action: Hide = [Note]
	 *  - form_type: 'new_form'
	 */
	test('BR on Task New Form: Should include br_validation_excludes token when field is hidden', async function (assert) {
		assert.expect(2);

		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['description'], property: 'hide' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Fill required fields
		await Tasks.newForm.fillTitle('Test task');
		// Set status to "Completed" (option index: 2, backend value: 3) to trigger BR that hides description
		await Tasks.newForm.selectStatus('2');
		await settled();

		// Intercept save request to check br_validation_excludes
		let brToken = null;
		this.server.post('/api/_/tickets/:id/tasks', (_schema, request) => {
			const requestBody = JSON.parse(request.requestBody);
			brToken = requestBody.br_validation_excludes;
			return { tasks: [{ id: 1, title: 'Test task', status: 3 }] };
		});

		// Submit the form
		await Tasks.newForm.save();
		await settled();

		assert.ok(brToken, 'br_validation_excludes token is present in request');

		const decodedToken = await decodeJWT(brToken);
		assert.ok(decodedToken.hidden.includes('description'), 'Description field is in hidden array');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Completed (value: 3)
	 *  - Action: Hide = [Note]
	 *  - form_type: 'new_form'
	 */
	test('BR on Task New Form: Hidden field state should reset when form is reopened', async function (assert) {
		assert.expect(3);

		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['description'], property: 'hide' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		// Open new form
		await click('[data-test-add-task-btn]');

		// Verify description is visible initially (status is Open by default)
		assert.ok(Tasks.newForm.hasFieldDescription, 'Description field is visible initially');

		// Change status to Completed to trigger BR
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		// Verify description is hidden after BR executes
		assert.notOk(Tasks.newForm.hasFieldDescription, 'Description is hidden when status is Completed');

		// Close the form
		await click('[data-test-id="modal-cancel"]');

		// Open new form again
		await click('[data-test-add-task-btn]');

		assert.ok(Tasks.newForm.hasFieldDescription, 'Description should be visible when form is reopened with Open status');
	});

	/**
	 * BR:
	 * 	- Condition: Status = Completed (value: 3)
	 *  - Action: Validate Form on Submission
	 *  - form_type: 'new_form'
	 */
	test('BR on Task New Form: Validation rule should block form submission when condition is met', async function (assert) {
		assert.expect(1);

		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asValidationRule', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['Task cannot be created with Completed status'], property: 'message' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		const dangerFlash = spyFlashMessage('danger');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Fill required fields
		await Tasks.newForm.fillTitle('Test task');
		// Set status to "Completed" (option index: 2, backend value: 3) to trigger BR validation rule
		await Tasks.newForm.selectStatus('2');
		await settled();

		// Try to submit the form
		await Tasks.newForm.save();
		await settled();

		// Verify BR validation blocked submission and showed error
		assert.ok(dangerFlash.calledOnce, 'Error message is shown, form submission blocked');
	});

	/**
	 * BR:
	 * 	- Condition: Notify Before = 2 Hours (value: 7200)
	 *  - Action: Remove Options = [In Progress] (value: 2) from Status field
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR removes options for default dropdown fields in parent Add Task panel
	 */
	test('BR on Task New Form: Remove options should filter status dropdown choices', async function (assert) {
		assert.expect(2);

		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'remove', values: [2] }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initially "In Progress" status option should be available
		assert.ok(await Tasks.newForm.checkIfStatusOptionExists('In Progress'), 'In Progress option exists initially');

		// Set Notify Before to "2 Hours" (option index: 5, value: 7200) to trigger BR
		await Tasks.newForm.openNotifyBeforeDropdown();
		await settled();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		// After BR, "In Progress" should be removed from status dropdown
		assert.notOk(await Tasks.newForm.checkIfStatusOptionExists('In Progress'), 'In Progress option is removed by BR');
	});

	/**
	 * BR 1: Condition: Status is_not "Completed" (value: 3) → Action: Disable [Notify Before]
	 * BR 2: Condition: Group is_empty → Action: Hide [Owner]
	 * BR 3: Condition: Group is_not_empty → Action: Disable [Owner]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task forms dropdown field matched with 'is not' condition
	 *  - Verify Task forms dropdown field matched with 'is empty' condition
	 *  - Verify Task forms dropdown field matched with 'is not empty' condition
	 */
	test('BR on Task New Form: Dropdown is_not, is_empty, is_not_empty conditions', async function (assert) {
		assert.expect(6);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Status is_not "Completed" (value: 3) → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '3', operator: 'is_not', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		// BR 2: Group is_empty → Hide Owner
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'group_id', value: null, operator: 'is_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'hide' }] }
		});

		// BR 3: Group is_not_empty → Disable Owner
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'group_id', value: null, operator: 'is_not_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initial: Status = Open (not Completed), Group is empty
		// BR1 matches (is_not Completed), BR2 matches (is_empty), BR3 fails (is_not_empty)
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled - Status is not Completed');
		assert.notOk(Tasks.newForm.hasFieldOwnerId, 'Owner hidden - Group is empty');

		// Set Group → BR2 fails (is_empty), BR3 matches (is_not_empty)
		await Tasks.newForm.selectGroup('Hardware Team');
		await settled();

		assert.ok(Tasks.newForm.hasFieldOwnerId, 'Owner visible - Group is not empty');
		assert.equal(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner disabled - Group is not empty');

		// Set Status to Completed → BR1 fails (is_not Completed)
		await Tasks.newForm.selectStatus('2'); // index 2 = Completed (value 3)
		await settled();

		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before enabled - Status is Completed');
		assert.equal(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner still disabled - Group is still not empty');
	});

	/**
	 * BR:
	 * 	- Condition: Status is "In Progress" (value: 2)
	 *  - Action: Remove options from Group and Owner (Assign To) fields
	 *  - form_type: 'new_form'
	 */
	test('BR on Task New Form: Remove options from Group and Owner when Status is In Progress', async function (assert) {
		assert.expect(6);

		await mockAgentsGroupsData.bind(this)();

		// BR: Status is "In Progress" (value: 2) → Remove one option from Group and one from Owner
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: {
				action: [
					{ name: ['group_id'], property: 'remove', values: [10] },
					{ name: ['owner_id'], property: 'remove', values: [2] }
				]
			}
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initially Status = Open, BR doesn't match → All options should be available
		assert.ok(await Tasks.newForm.checkIfGroupOptionExists('Supplier Management Team'), 'Supplier Management Team option exists initially');
		assert.ok(await Tasks.newForm.checkIfOwnerOptionExists('Jack'), 'Jack option exists initially');

		// Set Status to "In Progress" → BR matches → Options removed
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		// After BR, removed options should not be available
		assert.notOk(await Tasks.newForm.checkIfGroupOptionExists('Supplier Management Team'), 'Supplier Management Team option is removed by BR');
		assert.notOk(await Tasks.newForm.checkIfOwnerOptionExists('Jack'), 'Jack option is removed by BR');

		// Select the empty option (first option)
		await FormFields.selectSingle('groupId', 0);
		await settled();

		// Verify removed options are still not available
		assert.notOk(await Tasks.newForm.checkIfGroupOptionExists('Supplier Management Team'), 'Supplier Management Team option is still removed after selecting different group');
		assert.notOk(await Tasks.newForm.checkIfOwnerOptionExists('Jack'), 'Jack option is still removed after selecting different group');
	});

	/**
	 * BR:
	 * 	- Condition: Title is not empty
	 *  - Action: Disable = [Group]
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Text is not empty on default text field in parent Add Task panel
	 */
	test('BR on Task New Form: Text field change should trigger BR execution', async function (assert) {
		assert.expect(2);

		await mockAgentsGroupsData.bind(this)();

		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: null, operator: 'is_not_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group field is enabled when title is empty');

		// Type in title field to trigger BR
		await Tasks.newForm.fillTitle('Test Task Title');
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group field is disabled when title is not empty');
	});

	/**
	 * BR 1:
	 * 	- Condition: Title is empty
	 *  - Action: Disable = [Group]
	 * BR 2:
	 * 	- Condition: Title is "Test" (exact match)
	 *  - Action: Disable = [Notify Before]
	 *  - form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Text is empty on default text field in parent Add Task panel
	 *  - Verify Task BR condition Text is on default text field in parent Add Task panel
	 */
	test('BR on Task New Form: Text field is_empty and is (exact match) conditions', async function (assert) {
		assert.expect(6);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Title is_empty → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: null, operator: 'is_empty', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: Title is "Test" (exact match) → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'Test', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initially Title is empty → is_empty matches, Group disabled; is doesn't match, Notify Before enabled
		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group is disabled when Title is empty (is_empty matches)');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before is enabled when Title is empty (is does not match)');

		// Type "Test" → is_empty doesn't match, is matches
		await Tasks.newForm.fillTitle('Test');
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group is enabled when Title is "Test" (is_empty does not match)');
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before is disabled when Title is "Test" (is matches)');

		// Type "Testing" → neither matches
		await Tasks.newForm.fillTitle('Testing');
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group is enabled when Title is "Testing" (is_empty does not match)');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before is enabled when Title is "Testing" (is does not match)');
	});

	/**
	 * BR 1: Condition: Title contains "ask" → Action: Disable = [Group]
	 * BR 2: Condition: Title does_not_contain "xyz" → Action: Disable = [Notify Before]
	 * BR 3: Condition: Title starts_with "Task" → Action: Disable = [Owner]
	 * BR 4: Condition: Title ends_with "Title" → Action: Hide = [Status]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR condition Text contains on default text field in parent Add Task panel
	 *  - Verify Task BR condition Text does not contain on default text field in parent Add Task panel
	 *  - Verify Task BR condition Text starts with on default text field in parent Add Task panel
	 *  - Verify Task BR condition Text ends with on default text field in parent Add Task panel
	 */
	test('BR on Task New Form: Text field contains, does_not_contain, starts_with, ends_with conditions', async function (assert) {
		assert.expect(12);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Title contains "ask" → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'ask', operator: 'contains', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: Title does_not_contain "xyz" → Disable Notify Before
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'xyz', operator: 'does_not_contain', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['notify_before'], property: 'disable' }] }
		});

		// BR 3: Title starts_with "Task" → Disable Owner
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'Task', operator: 'starts_with', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'disable' }] }
		});

		// BR 4: Title ends_with "Title" → Hide Status
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'title', value: 'Title', operator: 'ends_with', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['status'], property: 'hide' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Type "Task Title" → All 4 conditions match
		await Tasks.newForm.fillTitle('Task Title');
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled - "Task Title" contains "ask"');
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled - "Task Title" does not contain "xyz"');
		assert.equal(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner disabled - "Task Title" starts with "Task"');
		assert.notOk(Tasks.newForm.hasFieldStatus, 'Status hidden - "Task Title" ends with "Title"');

		// Type "My Task" → Only contains + does_not_contain match
		await Tasks.newForm.fillTitle('My Task');
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled - "My Task" contains "ask"');
		assert.equal(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before disabled - "My Task" does not contain "xyz"');
		assert.notEqual(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner enabled - "My Task" does not start with "Task"');
		assert.ok(Tasks.newForm.hasFieldStatus, 'Status visible - "My Task" does not end with "Title"');

		// Type "xyz" → Only does_not_contain fails
		await Tasks.newForm.fillTitle('xyz');
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled - "xyz" does not contain "ask"');
		assert.notEqual(Tasks.newForm.notifyBeforeField.isDisabled, 'true', 'Notify Before enabled - "xyz" contains "xyz"');
		assert.notEqual(Tasks.newForm.ownerIdField.isDisabled, 'true', 'Owner enabled - "xyz" does not start with "Task"');
		assert.ok(Tasks.newForm.hasFieldStatus, 'Status visible - "xyz" does not end with "Title"');
	});

	/**
	 * BR 1: Condition: Status = In Progress → Action: Hide [Group]
	 * BR 2: Condition: Notify Before = 2 Hours → Action: Show [Group]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR conflict on same field: show and hide rules in parent Add Task panel
	 */
	test('BR on Task New Form: Conflict resolution - show and hide on same field', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Status = In Progress (value: 2) → Hide Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'hide' }] }
		});

		// BR 2: Notify Before = 2 Hours (value: 7200) → Show Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'show' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Status = Open, Notify Before = Never
		assert.notOk(Tasks.newForm.hasFieldGroupId, 'Group hidden initially');

		// Status = In Progress, Notify Before = Never
		await Tasks.newForm.selectStatus('1');
		await settled();

		assert.notOk(Tasks.newForm.hasFieldGroupId, 'Group hidden when only hide rule matches');

		// Status = In Progress, Notify Before = 2 Hours
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		assert.ok(Tasks.newForm.hasFieldGroupId, 'Group visible when both rules match');

		// Status = Open, Notify Before = 2 Hours
		await Tasks.newForm.selectStatus('0');
		await settled();

		assert.ok(Tasks.newForm.hasFieldGroupId, 'Group visible when only show rule matches');
	});

	/**
	 * BR 1: Condition: Status = In Progress → Action: Disable [Group]
	 * BR 2: Condition: Notify Before = 2 Hours → Action: Enable [Group]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR conflict on same field: enable and disable rules in parent Add Task panel
	 */
	test('BR on Task New Form: Conflict resolution - enable and disable on same field', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Status = In Progress (value: 2) → Disable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: Notify Before = 2 Hours (value: 7200) → Enable Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'enable' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Status = Open, Notify Before = Never
		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled initially');

		// Status = In Progress, Notify Before = Never
		await Tasks.newForm.selectStatus('1');
		await settled();

		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled when only disable rule matches');

		// Status = In Progress, Notify Before = 2 Hours
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled when both rules match');

		// Status = Open, Notify Before = 2 Hours
		await Tasks.newForm.selectStatus('0');
		await settled();

		assert.notEqual(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group enabled when only enable rule matches');
	});

	/**
	 * BR 1: Condition: Status = In Progress → Action: Mandate [Group]
	 * BR 2: Condition: Notify Before = 2 Hours → Action: Unmandate [Group]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR conflict on same field: mandate and non‑mandate rules in parent Add Task panel
	 */
	test('BR on Task New Form: Conflict resolution - mandate and unmandate on same field', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Status = In Progress (value: 2) → Mandate Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'mandate' }] }
		});

		// BR 2: Notify Before = 2 Hours (value: 7200) → Unmandate Group
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'notify_before', value: '7200', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['group_id'], property: 'unmandate' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Status = Open, Notify Before = Never
		assert.ok(Tasks.newForm.groupIdField.isRequired, 'Group required initially');

		// Status = In Progress, Notify Before = Never
		await Tasks.newForm.selectStatus('1');
		await settled();

		assert.ok(Tasks.newForm.groupIdField.isRequired, 'Group required when only mandate rule matches');

		// Status = In Progress, Notify Before = 2 Hours
		await Tasks.newForm.openNotifyBeforeDropdown();
		await Tasks.newForm.selectNotify2Hours();
		await settled();

		assert.notOk(Tasks.newForm.groupIdField.isRequired, 'Group not required when both rules match');

		// Status = Open, Notify Before = 2 Hours
		await Tasks.newForm.selectStatus('0');
		await settled();

		assert.notOk(Tasks.newForm.groupIdField.isRequired, 'Group not required when only unmandate rule matches');
	});

	/**
	 * BR 1: Condition: Current user first_name contains "Support" → Action: Disable [Group]
	 * BR 2: Condition: Current user first_name contains "Admin" → Action: Hide [Owner]
	 * form_type: 'new_form'
	 * 
	 * Mirage returns current_user with first_name: "Support", email: "sample@freshservice.com"
	 * So BR 1 should match, BR 2 should not match
	 * 
	 * Scenarios covered:
	 *  - Verify Logged In user fields condition is being matched on Task BR
	 */
	test('BR on Task New Form: Current user condition - first_name contains', async function (assert) {
		assert.expect(2);

		await mockAgentsGroupsData.bind(this)();

		// BR 1: Current user first_name contains "Support" → Disable Group (should match)
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'first_name', value: 'Support', operator: 'contains', evaluate_on: 'current_user' }] },
			action_data: { action: [{ name: ['group_id'], property: 'disable' }] }
		});

		// BR 2: Current user first_name contains "Admin" → Hide Owner (should NOT match)
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'first_name', value: 'Admin', operator: 'contains', evaluate_on: 'current_user' }] },
			action_data: { action: [{ name: ['owner_id'], property: 'hide' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// BR 1 matches (first_name "Support" contains "Support") → Group disabled
		assert.equal(Tasks.newForm.groupIdField.isDisabled, 'true', 'Group disabled - current user first_name contains "Support"');

		// BR 2 does not match (first_name "Support" does not contain "Admin") → Owner visible
		assert.ok(Tasks.newForm.hasFieldOwnerId, 'Owner visible - current user first_name does not contain "Admin"');
	});

	/**
	 * BR: Condition: Status = In Progress (value: 2) → Action: Hide [cf_custom_checkbox]
	 * form_type: 'new_form'
	 * 
	 * Scenarios covered:
	 *  - Verify Task BR hides the custom checkbox field in parent Add Task panel
	 */
	test('BR on Task New Form: Custom checkbox field action - hide', async function (assert) {
		assert.expect(4);

		await mockAgentsGroupsData.bind(this)();

		// Add custom checkbox field to task fields
		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([
				...schema.db.ticketTaskFields,
				{
					id: "cf-checkbox-001",
					name: "cf_custom_checkbox",
					default: false,
					position: 15,
					deleted: false,
					required: false,
					visible: true,
					label: "Custom Checkbox",
					type: 1006,
					dom_type: "checkbox",
					field_options: { required_for_create: "false", required_for_closure: "false" },
					choices: [],
					choices_hash: {}
				}
			]);
			return { ticket_task_fields: fields };
		});

		// BR: Status = In Progress (2) → Hide cf_custom_checkbox
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: 2,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['customField.cf_custom_checkbox'], property: 'hide' }] }
		});

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initial: Status = Open → No BR matches → cf_custom_checkbox visible
		assert.ok(Tasks.newForm.hasFieldCustomCheckbox, 'Custom checkbox is visible initially');

		// Change to In Progress → BR matches → cf_custom_checkbox hidden
		await Tasks.newForm.selectStatus('1'); // index 1 = In Progress (value 2)
		await settled();

		assert.notOk(Tasks.newForm.hasFieldCustomCheckbox, 'Custom checkbox is hidden when Status = In Progress');

		// Fill required fields
		await Tasks.newForm.fillTitle('Test task');

		// Intercept save request to check br_validation_excludes
		let brToken = null;
		this.server.post('/api/_/tickets/:id/tasks', (_schema, request) => {
			const requestBody = JSON.parse(request.requestBody);
			brToken = requestBody.br_validation_excludes;
			return { tasks: [{ id: 1, title: 'Test task', status: 2 }] };
		});

		// Submit the form
		await Tasks.newForm.save();
		await settled();

		assert.ok(brToken, 'br_validation_excludes token is present in request');

		const decodedToken = await decodeJWT(brToken);
		// For task modules, customFieldsFormatter removes prefix but doesn't append accountId
		assert.ok(decodedToken.hidden.includes('cf_custom_checkbox'), 'Custom checkbox field is in hidden array');
	});

	/**
	 * BR:
	 * 	- Condition: Status = In Progress (value: 2)
	 *  - Action: Remove Options = [HR workspace] from workspace_id field
	 *  - form_type: 'new_form'
	 *
	 * Scenarios covered:
	 *  - Verify Task BR removes options for workspace field in parent Add Task panel
	 *  - Verify Task BR remove options are reversed when condition no longer matches
	 */
	test('BR on Task New Form: Remove options should filter workspace dropdown choices', async function (assert) {
		assert.expect(3);

		let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

		const workspaces = await this.store.findAll('workspace');
		const itWorkspace = workspaces.find((ws) => ws.templateType === TEMPLATE_TYPES.it);
		const hrWorkspace = workspaces.find((ws) => ws.templateType === TEMPLATE_TYPES.hr);

		await mockAgentsGroupsData.bind(this)();

		const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: sortedIds,
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_ticket_tasks: sortedIds.map(ws_id => +ws_id) } } });

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD, ...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields
			};
		});

		// BR: Status = In Progress (value: 2) → Remove HR workspace from workspace_id
		this.server.create('business-rule', 'forTicketTaskModule', 'asReversible', {
			workspace_id: itWorkspace.id,
			condition_data: { all: [{ name: 'status', value: '2', operator: 'is', evaluate_on: 'ticket_task' }] },
			action_data: { action: [{ name: ['workspace_id'], property: 'remove', values: [+hrWorkspace.id] }] }
		});

		setProperties(this, await getComponentProps(this.store));

		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('model.workspaceId', itWorkspace.id);

		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Initially HR workspace option should be available
		assert.ok(await Tasks.newForm.checkIfWorkspaceOptionExists(hrWorkspace.name), `${hrWorkspace.name} workspace option exists initially`);

		// Set Status to "In Progress" (option index: 1, value: 2) to trigger BR
		await Tasks.newForm.selectStatus('1');
		await settled();

		// After BR, HR workspace should be removed from workspace dropdown
		assert.notOk(await Tasks.newForm.checkIfWorkspaceOptionExists(hrWorkspace.name), `${hrWorkspace.name} workspace option is removed by BR`);

		// Set Status back to "Open" (option index: 0, value: 1) to reverse BR
		await Tasks.newForm.selectStatus('0');
		await settled();

		// After reversal, HR workspace option should be available again
		assert.ok(await Tasks.newForm.checkIfWorkspaceOptionExists(hrWorkspace.name), `${hrWorkspace.name} workspace option is restored after BR reversal`);
	});

	test('BR on Task Form: Should handle form submission successfully with empty business rules', async function (assert) {
		assert.expect(2);

		const successFlash = spyFlashMessage('success');
		await mockAgentsGroupsData.bind(this)();

		// Enable BR feature but don't create any business rules - API returns empty array
		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Submit form to verify it works without BR
		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await Tasks.newForm.save();
		await settled();

		assert.ok(successFlash.calledOnce, 'Task created successfully without BR rules');
		assert.notOk(Tasks.newForm.exists, 'Form modal closed after successful submission');
	});

	test('BR on Task Form: Should show error message when backend returns violated_business_rules', async function (assert) {
		assert.expect(1);

		await mockAgentsGroupsData.bind(this)();

		stubCurrentAccount({
			features: ['business_rules'],
			temp_features: ['itsm_task_business_rule']
		});

		const dangerFlash = spyFlashMessage('danger');
		const intl = this.owner.lookup('service:intl');

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-add-task-btn]');

		// Fill required fields
		await Tasks.newForm.fillTitle('Test task');
		await settled();

		// Mock to return violated_business_rules error
		this.server.post('/api/_/tickets/:id/tasks', function () {
			return new Response(
				400,
				{},
				{
					errors: [{
						code: 'violated_business_rules',
						description: { field_is_mandatory: 'group_id' },
						message: 'Business Rules Violated'
					}]
				}
			);
		});

		// Submit the form
		await Tasks.newForm.save();
		await settled();

		const expectedMessage = intl.t('fs.tickets.errors.violated_business_rules') + intl.t('fs.tickets.errors.business_rules_code.field_is_mandatory', { label: 'Group' });
		assert.ok(dangerFlash.calledOnceWith(expectedMessage), 'Error message matches BR violation');
	});

	test('[test-id: 61816472, 61816471, 61816477, 61816483, 61816476, 61816474, 61816482, 61816478, 61816479, 61816480, 61816481, 61816502, 61816503, 61816504, 61816505] Add form renders formula fields as read-only with configured labels and output types', async function (assert) {
		assert.expect(21);
		await mockAgentsGroupsData.bind(this)();

		stubTaskFormulaEvaluation(this.server, this.moment);

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		// Verify Formula field order is maintained as configured by admin for Ticket module
		// Verify multiple Formula fields are rendered separately for Ticket module
		// Verify maximum 5 Formula fields are rendered correctly for Ticket module
		// Verify Formula field is rendered as read-only in Add Task
		const formulaTaskFields = ['cf_formula_string', 'cf_formula_decimal', 'cf_formula_boolean', 'cf_formula_date', 'cf_formula_datetime'];
		formulaTaskFields.forEach((fieldName) => {
			assert.ok(Tasks.newForm.hasFormulaField(fieldName), ` Formula ${fieldName} field is rendered`);
			assert.true(Tasks.newForm.isFormulaFieldReadonly(fieldName), ` Formula ${fieldName} is read-only`);
		});

		// Verify Formula field labels are shown as configured (from fixture/db)
		const taskFields = A(this.server.db.ticketTaskFields);
		formulaTaskFields.forEach((fieldName) => {
			const expectedLabel = taskFields.findBy('name', fieldName)?.label;
			assert.equal(Tasks.newForm.formulaFieldLabel(fieldName), expectedLabel, ` Formula ${fieldName} uses configured label from db`);
		});

		await fillIn(Tasks.newForm.inputTextSelector, 'Test');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');
		await fillIn(Tasks.newForm.inputNumASelector, '30');
		await triggerEvent(Tasks.newForm.inputNumASelector, 'blur');
		await fillIn(Tasks.newForm.inputNumBSelector, '4');
		await triggerEvent(Tasks.newForm.inputNumBSelector, 'blur');

		const nextDay = this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		const expectedDate = this.moment.moment(nextDay).add(7, 'days').format('DD MMM, YYYY');
		const expectedDateTime = this.moment.moment(nextDay).add(1, 'days').format('DD MMM, YYYY');
		await FormFields.calendarSelectSingleDate('customField.cf_input_date', nextDay);
		const formulaDateField = await FormFields.getDataForField('customField.cf_formula_date', false);
		const formulaDateTimeField = await FormFields.getDataForField('customField.cf_formula_datetime', false);

		// Verify Formula field computes value when agent fills input fields for Ticket module, 
		// Verify Formula field with String output type displays correctly for Ticket module
		// Verify Formula field when user enter input for Ticket Task module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_string'), 'Result: Test', 'String output is displayed');

		// Verify Formula field with Number output type displays correctly for Ticket module
		// Verify Formula field with Decimal output type displays correctly for Ticket module
		assert.equal(Tasks.newForm.formulaFieldNumber('cf_formula_decimal'), 7.5, 'Decimal output is displayed');

		// Verify Formula field with Boolean output type displays as checkbox icon for Ticket module
		// Verify multiple Formula fields depending on same input update simultaneously for Ticket module
		// Verify Formula fields with interdependent inputs compute correctly for Ticket module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_boolean'), 'on', 'Boolean output is displayed as checked');

		// Verify Formula field updates instantly when Date field is selected for Ticket module
		// Verify Formula field with Date output type displays in MM/DD/YYYY format for Ticket module
		// Verify Formula field with DateTime output type displays correctly for Ticket module
		assert.equal(formulaDateField.selected, expectedDate, 'Formula Date field output is displayed');
		assert.equal(formulaDateTimeField.selected[0], expectedDateTime, 'Formula Date time field output is displayed');
		assert.equal(formulaDateTimeField.selected[1], '10:00 AM', 'Formula time field output is displayed');
	});

	test('[task-formula] Formula setup is skipped when formula flag is false', async function(assert) {
		assert.expect(3);
		await mockAgentsGroupsData.bind(this)();

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			const fields = A(schema.db.ticketTaskFields).map((field) => {
				if (field.name === 'cf_formula_string') {
					return {
						...field,
						input_type: 'formula-field',
						field_options: {
							...field.field_options,
							formula: 'false'
						}
					};
				}
				return field;
			});

			return { ticket_task_fields: fields };
		});

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		assert.ok(Tasks.newForm.hasFormulaField('cf_formula_string'), 'Field is rendered');
		assert.false(Tasks.newForm.isFormulaFieldReadonly('cf_formula_string'), 'Field stays editable when formula flag is false');
		await fillIn('[data-test-field-name="customField.cf_formula_string"] input', 'manual value');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_string'), 'manual value', 'Field accepts manual input');
	});

	test('[test-id: 61816517, 61816516, 61816515, 61816511, 61816512] Formula field computation in task edit form for Ticket module', async function(assert) {
		assert.expect(15);
		await mockAgentsGroupsData.bind(this)();

		stubTaskFormulaEvaluation(this.server, this.moment);

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await fillIn(Tasks.newForm.inputTextSelector, 'Test');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');
		await fillIn(Tasks.newForm.inputNumASelector, '30');
		await triggerEvent(Tasks.newForm.inputNumASelector, 'blur');
		await fillIn(Tasks.newForm.inputNumBSelector, '4');
		await triggerEvent(Tasks.newForm.inputNumBSelector, 'blur');
		const nextDay = this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD");
		await FormFields.calendarSelectSingleDate('customField.cf_input_date', nextDay);
		await Tasks.newForm.save();
		await settled();

		let taskItems = document.querySelectorAll('.task-list .task-item');
		let lastCreatedTaskItem = taskItems[taskItems.length - 1];

		await click(lastCreatedTaskItem.querySelector('[data-test-task-item-more-trigger]'));
		await click(lastCreatedTaskItem.querySelector('[data-test-task-item-more-edit]'));

		const formulaTaskFields = ['cf_formula_string', 'cf_formula_decimal', 'cf_formula_boolean', 'cf_formula_date', 'cf_formula_datetime'];
		const formulaDateField = await FormFields.getDataForField('customField.cf_formula_date', false);
		const formulaDateTimeField = await FormFields.getDataForField('customField.cf_formula_datetime', false);
		const expectedDate = this.moment.moment(nextDay).add(7, 'days').format('DD MMM, YYYY');
		const expectedDateTime = this.moment.moment(nextDay).add(1, 'days').format('DD MMM, YYYY');

		//Verify Formula field maintains read-only state in Edit form for Ticket module
		formulaTaskFields.forEach((fieldName) => {
			assert.true(Tasks.newForm.isFormulaFieldReadonly(fieldName), ` Formula ${fieldName} is read-only in Edit form`);
		});

		// Verify Formula field displays pre-computed value on Edit Task form load for Ticket module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_string'), 'Result: Test', 'String output is displayed');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_decimal'), '7.5', 'Decimal output is displayed');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_boolean'), 'on', 'Boolean output is displayed as checked');
		assert.equal(formulaDateField.selected, expectedDate, 'Formula Date field output is displayed');
		assert.equal(formulaDateTimeField.selected[0], expectedDateTime, 'Formula Date time field output is displayed');
		assert.equal(formulaDateTimeField.selected[1], '10:00 AM', 'Formula time field output is displayed');

		await fillIn(Tasks.newForm.inputTextSelector, 'Edited Test');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');
		await fillIn(Tasks.newForm.inputNumASelector, '42');
		await triggerEvent(Tasks.newForm.inputNumASelector, 'blur');
		await fillIn(Tasks.newForm.inputNumBSelector, '5');
		await triggerEvent(Tasks.newForm.inputNumBSelector, 'blur');

		//Verify Formula field recalculates when input fields are changed in Edit form for Ticket module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_string'), 'Result: Edited Test', 'String output is displayed');
		//Verify all Formula fields recalculate correctly in Edit form for Ticket module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_decimal'), '8.4', 'Decimal output is displayed');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_boolean'), 'on', 'Boolean output is displayed as checked');

		//Verify Formula field reverted to empty state when input is cleared in Edit form for Ticket Task module
		await fillIn(Tasks.newForm.inputNumASelector, '');
		await triggerEvent(Tasks.newForm.inputNumASelector, 'blur');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_decimal'), '', 'Formula field displays empty text when inputs missing');
	});

	test('[test-id: 61816475][FCT] Verify Formula field shows friendly text when input fields are empty for Ticket module', async function(assert) {
		await mockAgentsGroupsData.bind(this)();

		stubTaskFormulaEvaluation(this.server, this.moment);

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		await fillIn(Tasks.newForm.inputNumASelector, '30');
		await triggerEvent(Tasks.newForm.inputNumASelector, 'blur');

		// Verify Formula field shows friendly text when input fields are empty for Ticket module
		// Verify Formula field remains empty when input has invalid value for Ticket Task module
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_decimal'), '', 'Formula field displays empty text when inputs missing');

		await fillIn(Tasks.newForm.inputNumBSelector, '4');
		await triggerEvent(Tasks.newForm.inputNumBSelector, 'blur');
		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_decimal'), '7.5', 'Formula field computes value correctly');
	});

	test('[test-id: 61816507, 61816506][FCT] Verify Formula field remains empty when computation fails for Ticket module', async function(assert) {
		await mockAgentsGroupsData.bind(this)();

		stubTaskFormulaEvaluation(this.server, this.moment);

		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		this.server.post('/api/_/ws/:workspaceId/expression-evaluation/evaluate', () => {
			return new Response(500, {}, { error: 'Evaluation failed' });
		});

		await fillIn(Tasks.newForm.inputTextSelector, 'Test');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');

		assert.equal(Tasks.newForm.formulaFieldValue('cf_formula_string'), '', 'Formula field handles computation failure gracefully');
	});

	test('[test-id: 61816510][FCT] Verify error toast is displayed when Formula field is deleted by admin while agent has form open for Ticket module', async function(assert) {
		await mockAgentsGroupsData.bind(this)();
		const dangerFlash = spyFlashMessage('danger');

		stubTaskFormulaEvaluation(this.server, this.moment);
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();
		await click('[data-test-add-task-btn]');

		this.server.post('/api/_/tickets/:id/tasks', () => {
			return new Response(400, {}, {
				errors: [{ message: 'Formula field was deleted by admin' }]
			});
		});

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);
		await fillIn(Tasks.newForm.inputTextSelector, 'Test');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');
		await Tasks.newForm.save();
		await settled();

		// Verify error toast when Formula field is deleted by admin while agent has form open for Ticket module
		assert.ok(dangerFlash.calledOnce, 'Error toast is shown when save fails after formula field deletion');
	});

	test('[test-id: 61816518][FCT] Verify error toast when Formula field is deleted during Edit for Ticket module', async function(assert) {
		await mockAgentsGroupsData.bind(this)();
		const dangerFlash = spyFlashMessage('danger');

		stubTaskFormulaEvaluation(this.server, this.moment);
		setProperties(this, await getComponentProps(this.store));
		await renderComponent();

		await click('[data-test-task-item-more-trigger]');
		await click('[data-test-task-item-more-edit]');

		this.server.put('/api/_/tickets/:ticketId/tasks/:taskId', () => {
			return new Response(400, {}, {
				errors: [{ message: 'Formula field was deleted by admin' }]
			});
		});

		await Tasks.newForm.fillTitle(MOCK_DATA.editTask.title);
		await fillIn(Tasks.newForm.inputTextSelector, 'Edited formula text');
		await triggerEvent(Tasks.newForm.inputTextSelector, 'blur');
		await Tasks.newForm.save();
		await settled();

		//Verify error toast when Formula field is deleted during Edit for Ticket module
		assert.ok(dangerFlash.calledOnce, 'Error toast is shown when edit save fails after formula field deletion');
	});

	test('MSP_ENV: Should render workspace field as disabled', async function (assert) {
		this.transformAgentGroup = (agents, groups) => {
			addAgentsAndGroupsIntoWs(agents, groups, 0, 0, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 3, 3, 2);
			addAgentsAndGroupsIntoWs(agents, groups, 5, 11, 3);
		};

		await mockAgentsGroupsData.bind(this)();

		let TEST_ESM_ACCOUNT = wsAccountSetup(this.server, this.store);

		const sortedIds = this.server.db.workspaces.map((ws) => ws.id);

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			workspaceOrderedIds: sortedIds,
		});
		stubCurrentUser({
			userData: { privileged_workspaces: { manage_ticket_tasks: [2, 3] } },
		});

		this.server.get('/api/_/ticket_task_fields', (schema) => {
			let fields = A([TASK_WS_FIELD, ...schema.db.ticketTaskFields]);
			return {
				ticket_task_fields: fields,
			};
		});

		setProperties(this, await getComponentProps(this.store));

		this.set('workspaces', this.owner.lookup('service:workspaces'));
		this.set('model.workspaceId', 2);
		const workspace = this.store.peekRecord('workspace', this.model.workspaceId);

		if (workspace) {
			workspace.set('state', CLIENT_STATES.active);
			this.set('model.workspace', workspace);
		}

		await renderComponent();
		await click('[data-test-add-task-btn]');

		await Tasks.newForm.fillTitle(MOCK_DATA.newTask.title);

		assert.ok(Tasks.newForm.hasFieldWorkspace, 'Workspace field is rendered');
		assert.equal(
			Tasks.newForm.workspaceField.isDisabled,
			'true',
			'Workspace field is rendered as disabled'
		);
	});
});