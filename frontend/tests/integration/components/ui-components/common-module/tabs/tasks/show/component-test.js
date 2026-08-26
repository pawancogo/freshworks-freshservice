import { A } from '@ember/array';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";

import { getNotifyBeforeValue } from 'freshservice/constants/common/tasks';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { TASK_WS_FIELD, addAgentsAndGroupsIntoWs, mockAgentsGroupsData, wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

module('Integration | Component | ui-components/common-module/tabs/tasks/show', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs:{
			common:{
				deactivated: "Deactivated",
			}
		}
	});

	hooks.beforeEach(async function() {
		this.set('store', this.owner.lookup("service:store"));
		this.server.loadFixtures('ticketTaskFields');
		this.server.loadFixtures('tasks');
		await this.store.findAll('ticket-task-field');
	});

	// Skipping due to random error in CI
	test('should render show modal with task details', async function(assert) {
		let modalTask = await this.store.findRecord('task', 220, { adapterOptions: { ticket_id: 345, moduleName: 'tickets' } });
		this.set('currentModalTask', modalTask);
		
		await render(hbs`<UiComponents::CommonModule::Tabs::Tasks::Show @model={{this.currentModalTask}} @moduleName="ticket" />`);
		const titleContent = this.element.querySelector('[data-test-id="title"]').textContent.trim();
		const descriptionContent = this.element.querySelector('[data-test-id="description"]').textContent.trim();
		const groupContent = this.element.querySelector('[data-test-id="group_id"]').textContent.trim();
		const agentContent = this.element.querySelector('[data-test-id="owner_id"]').textContent.trim();
		const notifyTime = this.element.querySelector('[data-test-id="notify_before"]').textContent.trim();
		assert.equal(titleContent, modalTask.title, "Title content is rendered");
		assert.equal(descriptionContent, modalTask.description, "Description content is rendered");
		assert.equal(groupContent, modalTask.group.name, "Group content is rendered");
		assert.equal(agentContent, modalTask.agent.name, "Agent content is rendered");
		assert.dom('[data-test-id="status"]').exists("Status content is rendered");
		assert.equal(notifyTime, getNotifyBeforeValue(modalTask.notifyBefore, this.intl), "Notify before content is rendered");
		assert.dom('[data-test-id="due_date"]').exists("Due date is shown");
	});

	// Skipping due to random error in CI
	test('should test workspace related details are shown in task details page', async function(assert) {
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

		await this.store.findAll('ticket-task-field');

		let modalTask = await this.store.findRecord('task', 220, { adapterOptions: { ticket_id: 345, moduleName: 'tickets' } });
		this.set('currentModalTask', modalTask);
		
		await render(hbs`<UiComponents::CommonModule::Tabs::Tasks::Show @model={{this.currentModalTask}} @moduleName="ticket" />`);

		assert.dom('[data-test-id="ws-logo"]').exists('Workspace Logo is rendered');

		let workspaceNameContent = this.element.querySelector('[data-test-id="workspace_id_value"]').textContent.trim();
		let workspaceObjById = this.store.peekRecord('workspace', modalTask.workspaceId);

		assert.equal(workspaceNameContent, workspaceObjById.name.trim(), 'Workspace content is rendered in multi workspace mode');
	});

	test('MSP_ENV: should test workspace related details are shown in task details page', async function(assert) {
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

		await this.store.findAll('ticket-task-field');

		let modalTask = await this.store.findRecord('task', 220, { adapterOptions: { ticket_id: 345, moduleName: 'tickets' } });
		const workspace = this.store.peekRecord('workspace', modalTask.workspaceId);

		if (workspace) {
		workspace.set('state', CLIENT_STATES.inactive);
		}
		this.set('currentModalTask', modalTask);
		
		await render(hbs`<UiComponents::CommonModule::Tabs::Tasks::Show @model={{this.currentModalTask}} @moduleName="ticket" />`);

		assert.dom('[data-test-id="ws-logo"]').exists('Workspace Logo is rendered');

		let workspaceNameContent = this.element.querySelector('[data-test-id="workspace_id_value"]').textContent.trim();
		let workspaceObjById = this.store.peekRecord('workspace', modalTask.workspaceId);

		assert.equal(workspaceNameContent, `${workspaceObjById.name.trim()} (Deactivated)`, 'Workspace content is rendered in multi workspace mode');
	});
});
