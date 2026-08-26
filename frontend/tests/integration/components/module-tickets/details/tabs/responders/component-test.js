import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setProperties, set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	clickTrigger,
	selectChoose,
} from 'ember-power-select/test-support/helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import AGENTS_GROUPS from 'freshservice/mirage/fixtures/agents_groups';
import ResponderTab from 'freshservice/tests/pages/components/module-tickets/details/tabs/responders';

const FIELD_DD_SELECTOR =
	'[data-test-id="multi-select-with-tabs"] .ember-basic-dropdown';

const MODIFIED_AGENTS_GROUPS = {
	agents: [{
		id: 21,
		name: 'Agent One',
		email: 'agent1@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	},{
		id: 22,
		name: 'Agent Two',
		email: 'agent2@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	},{
		id: 23,
		name: 'Agent 3',
		email: 'agent3@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	},{
		id: 24,
		name: 'Agent 4',
		email: 'agent4@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	},{
		id: 25,
		name: 'Agent 5',
		email: 'agent5@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	},{
		id: 26,
		name: 'Thomas',
		email: 'thomas@yopmail.com',
		deleted: false,
		member_of: [9, 24, 25],
		group_ids: [9, 24, 25],
		workspace_ids: [2, 8, 23],
		business_agent: false
	}],
	groups: [
		...AGENTS_GROUPS.groups,
		{
			id: 20125344,
			name: 'Sample Group 1',
			agent_ids: [1],
			ocs_schedule_id: 12,
			workspace_id: 23,
		},
		{
			id: 20125345,
			name: 'Sample Group 2',
			agent_ids: [1],
			ocs_schedule_id: 5,
			workspace_id: 23,
		},
		{
			id: 20125346,
			name: 'Sample Group 3',
			agent_ids: [1],
			ocs_schedule_id: 9,
			workspace_id: 23,
		},
		{
			id: 20125347,
			name: 'Sample Group 4',
			agent_ids: [1],
			ocs_schedule_id: 33,
			workspace_id: 23,
		},
		{
			id: 20125348,
			name: 'Sample Group 5',
			agent_ids: [1],
			ocs_schedule_id: 66,
			workspace_id: 23,
		},
		{
			id: 20125349,
			name: 'Sample Group 6',
			agent_ids: [1],
			ocs_schedule_id: 22,
			workspace_id: 23,
		},
	],
};

module(
	'Integration | Component | module-tickets/details/tabs/responders',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			set(this, 'sinon', getSinonContext());
			this.store = this.owner.lookup('service:store');
			this.server.create('ticket', {
				type: 'Incident',
				status: 2,
				priority: 2,
				workspace_id: 23,
			});
			const ticketModel = await this.store.findRecord('ticket', 1);
			this.server.get(
				'/api/_/bootstrap/agents_groups',
				() => MODIFIED_AGENTS_GROUPS
			);
			this.agentsGroupsService = this.owner.lookup('service:agents-groups');
			await this.agentsGroupsService.taskInstance;

			setProperties(this, {
				ticketModel,
				additionalOps: {
					getResponders: this.sinon.spy(),
				},
			});
		});

		async function renderComponent() {
			await render(hbs`
			<ModuleTickets::Details::Tabs::Responders
				@model =	{{this.ticketModel}}
				@additionalOps = {{this.additionalOps}}
			/>
		`);
		}

		const ticketAssignmentContainer = ResponderTab.ticketAssignmentContainer;

		test('it renders', async function (assert) {
			await renderComponent();
			assert.true(
				ResponderTab.assigneeHeader.isVisible,
				'Ticket assignee header is visible'
			);
			assert.true(
				ticketAssignmentContainer.assigneeLabel.isVisible,
				'Ticket assignee label is visible'
			);
			assert.true(
				ticketAssignmentContainer.groupAssigneeLabel.objectAt(0).isVisible,
				'Ticket group assignee label is visible'
			);
			assert.true(
				ticketAssignmentContainer.agentAssigneeLabel.objectAt(0).isVisible,
				'Ticket agent assignee label is visible'
			);
			assert.true(
				ticketAssignmentContainer.shiftDetails.isVisible,
				'Ticket group shift details is visible'
			);
			assert.true(
				ResponderTab.respondersHeader.isVisible,
				'Responder header is visible'
			);
			assert.true(
				ResponderTab.addResponderList.addResponderDropdown.isVisible,
				'Add responder dropdown is visible'
			);
		});

		test('it should add responders successfully', async function (assert) {
			let successFlashSpy = spyFlashMessage('success');
			await renderComponent();

			assert.false(
				ResponderTab.addResponderList.addResponderBtn.isVisible,
				'Add responder button is not visible'
			);

			await clickTrigger(FIELD_DD_SELECTOR);
			await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);
			await ResponderTab.addResponderList.addResponderDropdown.agentsTab.click();
			await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

			assert.true(
				ResponderTab.addResponderList.addResponderBtn.isVisible,
				'Add responder button is visible'
			);

			await ResponderTab.addResponderList.addResponderBtn.click();

			assert.ok(
				await successFlashSpy.calledOnce,
				'Success toaster message is displayed'
			);
		});

		test('it should throw error on adding responders', async function (assert) {
			let dangerFlashSpy = spyFlashMessage('danger');
			this.server.internalServerError = true;
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);
			await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', 0);

			assert.true(
				ResponderTab.addResponderList.addResponderBtn.isVisible,
				'Add responder button is visible'
			);

			await ResponderTab.addResponderList.addResponderBtn.click();

			assert.ok(
				await dangerFlashSpy.calledOnce,
				'Error toaster message is displayed'
			);
		});

		test('it should throw validation error on adding more than 5 responder group', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);
			for(let i=0; i<6; i++) {
				await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', i);
			}
			assert.ok(
				ResponderTab.addResponderList.isAddResponderBtnDisabled,
				'Add responder button is disabled'
			);
			assert.ok(
				ResponderTab.addResponderList.addResponderDropdown.error.includes(
					this.intl.t('fs.tickets.oncall_details.message.max_limit_reached')
				)
			);
		});

		test('it should throw validation error on adding more than 5 agents', async function (assert) {
			await renderComponent();

			await clickTrigger(FIELD_DD_SELECTOR);
			await ResponderTab.addResponderList.addResponderDropdown.agentsTab.click();
			for(let i=0; i<6; i++) {
				await selectChoose(FIELD_DD_SELECTOR, '.ember-power-select-option', i);
			}
			assert.ok(
				ResponderTab.addResponderList.isAddResponderBtnDisabled,
				'Add responder button is disabled'
			);
			assert.ok(
				ResponderTab.addResponderList.addResponderDropdown.error.includes(
					this.intl.t('fs.tickets.oncall_details.message.max_limit_reached')
				)
			);
		});

		test('it should render responder list', async function (assert) {
			this.server.create('incident-notification');
			this.ticketModel.groupId = 5;
			this.ticketModel.additionalData = await this.store.findRecord(
				'incident-notification',
				1
			);
			const groupResponders =
				this.ticketModel.additionalData.groupNotifications;
			const agentResponders =
				this.ticketModel.additionalData.agentNotifications;

			await renderComponent();

			const listItem = ResponderTab.list.objectAt(0);
			assert.equal(
				ResponderTab.list.length,
				groupResponders.length + agentResponders.length,
				'Responder list is rendered'
			);
			assert.true(listItem.icon.isVisible, 'Responder icon is visible');
			assert.true(listItem.name.isVisible, 'Name is visible');
			assert.true(listItem.details.isVisible, 'Details are visible');
			assert.true(listItem.status.isVisible, 'Status is visible');
			assert.true(
				listItem.shiftDetails.isVisible,
				'Shift container is visible'
			);

			assert.false(
				ResponderTab.list.objectAt(2).shiftDetails.isVisible,
				'Shift container is not visible for agent notification'
			);
		});

		test('it should show more shift link in assignee section when group notification has more shifts ', async function (assert) {
			this.server.create('incident-notification', 'withOncallNotification');
			this.ticketModel.responderId = 1;
			this.ticketModel.groupId = 5;
			this.ticketModel.additionalData = await this.store.findRecord(
				'incident-notification',
				1
			);
			await renderComponent();

			assert.true(
				ticketAssignmentContainer.shiftDetails.showMore.isVisible,
				'Show more shift link is visible'
			);

			ticketAssignmentContainer.shiftDetails.showMore.hover();

			await settled();
			let tooltip = document.querySelector('.tippy-content');
			assert.dom(tooltip).exists('Tooltip is visible');
		});
	}
);
