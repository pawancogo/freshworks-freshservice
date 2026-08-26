import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, waitUntil, fillIn, triggerKeyEvent } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import errorResponses from 'freshservice/tests/lib/error-responses';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import AssignToHelper from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import sinon from 'sinon';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

let MOCK_DATA = {
	errors: {
		bulkAction : { errors: [{code: "violated_agent_groups_items", ids: [12], message: "Invalid agent group combination"}] },
		bulkActionProblem : { errors: [{code: "mandatory_field_missing", ids: [1], message: "Update required Problem fields"}] },
		bulkActionChange : { errors: [{code: "mandatory_field_missing", ids: [1], message: "Update required Change fields"}] },
		bulkActionMultipleTicket: { errors: [{code: "violated_agent_groups_items", ids: [12, 12], message: "Invalid agent group combination"}] },
		groupField: { errors: [{field: 'group'}] },
		agentField:{ errors: [{field: 'agent'}] },
		agentID: { errors: [{field: 'agent_id'}] },
		groupID: { errors: [{field: 'group_id'}] },
		agentGroup:{ errors: [{field: 'agent_group'}] },
		businessRules:{ errors : [{code: 'violated_business_rules', detail: 'Business Rules Error', description: 'Business Rules Error - 400 Bad Req'}] },
		invalidPrivilege:{ errors : [{status: '403'}] }
	}
  }

function getDefaultProperties(properties = {}) {
	const sinon = getSinonContext();
	return {
		onBulkActionSuccessCallback: sinon.spy(),
		updateModal: sinon.spy(),
		bulkFailedItemsInfo: sinon.spy(),
		bulkSelectedItems: sinon.spy(),
		...properties
	}
}

const TEST_ESM_ACCOUNT = {
	isMultiWorkspaceMode: true,
	customTranslations: {"module_names": { "agent": "agent", "agents": "agents", "Agents": "Agents" }},
	features: ['business_rules'],
	temp_features: []
};

async function renderComponent() {
	await render(hbs`
  <UiComponents::AssignTo
    @row                            = {{this.newEntities}}
    @selectedRows                   = {{this.selectedRows}}
    @options                        = {{hash canEdit=true module=this.module}}
    @modulePlural                   = {{this.modulePlural}}
    @searchPlaceholder              = 'fs.common.search_agents_requesters'
    @assignToButton                 = {{this.assignToButton}}
    @updateModal                    = {{this.updateModal}}
    @onBulkActionSuccessCallback    = {{this.onBulkActionSuccessCallback}}
    @bulkFailedItemsInfo            = {{this.bulkFailedItemsInfo}}
    @bulkSelectedItems              = {{this.bulkSelectedItems}}
    @workspaceId                    = {{this.workspaceId}}
    @agentOnlyAssignment            = {{this.agentOnlyAssignment}}
    @externalAssignmentTask         = {{this.externalAssignmentTask}}
    @showAssignAgentUsingPolicy     = {{this.showAssignAgentUsingPolicy}}
		@skipPrivilegeCheck             = {{this.skipPrivilegeCheck}}
  />`
	);
}

async function getComponentProps(store, module = 'ticket', config = {}) {
	return {
		module,
		assignToButton: true,
		newEntities : await store.findAll(module).firstObject,
		selectedRows: await store.findAll(module),
		onBulkActionSuccessCallback: sinon.spy(),
		updateModal: sinon.spy(),
		bulkFailedItemsInfo: sinon.spy(),
		bulkSelectedItems: sinon.spy(),
		...config
	}
}

module('Integration | Component | ui-components/assign-to', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser({
			userData: {
				privileged_workspaces: {
					manage_tickets: [8, 11, 9, 12, 23],
					edit_changes: [8, 11, 9, 12, 23],
					edit_problems: [8, 11, 9, 12, 23]
				}
			}
		});
		stubCurrentAccount(TEST_ESM_ACCOUNT);
		set(this, 'store', this.owner.lookup('service:store'));

		this.mockAgentsGroupsApi = () => {
			this.server.get('/api/_/bootstrap/agents_groups', () => {
				let { agents, groups } = agentGroups;
				this.transformData(agents, groups);
				return agentGroups
			});
		}
		await this.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });
	});

	test('Should render Assign Filter Component', async function (assert) {
		this.server.loadFixtures('tickets');

		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));
		await renderComponent();

		assert.dom(AssignToHelper.assignTo.agentGroupTrigger).exists({ count: 1 });
	});

	test('Should open and close Assign Filter Component Dropdown', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));

		await renderComponent();

		assert.dom(AssignToHelper.assignTo.agentGroupTrigger).exists({ count: 1 });
		await click(AssignToHelper.assignTo.agentGroupTrigger);

		assert.dom(AssignToHelper.assignTo.agentGroupContent).exists({ count: 1 });

		await click(AssignToHelper.assignTo.agentGroupTrigger);

		assert.dom(AssignToHelper.assignTo.agentGroupContent).exists({ count: 0 });
	});

	test('Should execute custom search action', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));
		this.set('loadCustomAction', {
			perform: (searchName) => {
				let mockCustomActionData = [
					{ 'id': 41, displayName: 'agent one' },
					{ 'id': 42, displayName: 'current user' },
				]
				return mockCustomActionData.filter(data => data.displayName.includes(searchName));
			}
		})
		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		assert.dom(AssignToHelper.assignTo.agentGroupContent).exists();
	});

	test('Should be able to search agent', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));
		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'agent');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		assert.dom(AssignToHelper.assignTo.agentGroupItem).exists({count: 2});
	});

	test('Should not be able to search agent for invalid data', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));

		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'null value');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		assert.dom('.not-available').exists();
		assert.dom('.not-available').containsText(this.intl.t('fs.common.no_agents_available'), 'This displays expected message');
	});

	test('Should be able to search group', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, await getComponentProps(this.store, 'ticket', {assignToButton: false}));

		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Incident');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		assert.dom(AssignToHelper.assignTo.agentGroupItem).exists({count: 2});
	});

    test('Should be able to select the agent from nested dropdown in group and close', async function (assert) {
		this.server.loadFixtures('tickets');
        let tickets = await this.store.findAll('ticket');
        this.set('newEntities', tickets.firstObject);
        this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		await renderComponent();

        await click(AssignToHelper.assignTo.agentGroupTrigger);
        await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
        await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);

        const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
        const firstItem = dropdownItems[0];
        const secondItem = dropdownItems[1];

        assert.dom(secondItem).containsText('Agent One', 'This displays Agent One button in nested dropdown menu');
        assert.dom(firstItem).containsText(this.intl.t('fs.common.none'), 'This displays None button as expected');
		await click(secondItem);
		assert.dom(AssignToHelper.assignTo.agentEllipsis).containsText('Agent One', 'This displays Agent One button in nested dropdown menu');
    });

	test('Should handle business rules error response cases', async function (assert) {
		this.server.loadFixtures('tickets');
		let tickets = await this.store.findAll('ticket');
		let failureToasterSpy = spyFlashMessage("danger");
		const ERROR_TYPE = HTTP_STATUS_CODES.BadRequest;

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		this.server.put("/api/_/tickets/quick_action", () => {
			return MOCK_DATA.errors.businessRules
		}, +ERROR_TYPE);

		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);

		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		const secondItem = dropdownItems[1];

        await click(secondItem);
		assert.ok(failureToasterSpy.calledOnce);

	});

	test('Should handle Invalid Privilege error response cases', async function (assert) {
		this.server.loadFixtures('tickets');
		let tickets = await this.store.findAll('ticket');
		let failureToasterSpy = spyFlashMessage("danger");
		const ERROR_TYPE = HTTP_STATUS_CODES.Forbidden;

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		this.server.put("/api/_/tickets/quick_action", () => {
			return MOCK_DATA.errors.invalidPrivilege
		}, +ERROR_TYPE);

		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);

		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		const secondItem = dropdownItems[1];

        await click(secondItem);
		assert.ok(failureToasterSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.invalid_privilege')), 'Invalid Privileges forbidden error displayed as expected');

	});

	test('Should handle error response cases', async function (assert) {
		this.server.loadFixtures('tickets');
		let tickets = await this.store.findAll('ticket');
		let failureToasterSpy = spyFlashMessage("danger");
		const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		this.server.put("/api/_/tickets/quick_action", errorResponses[ERROR_TYPE], +ERROR_TYPE);

		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);

		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		const secondItem = dropdownItems[1];

        await click(secondItem);
		assert.ok(failureToasterSpy.calledOnce);

	});

	test('Should handle key press events ESC, SHIFT TAB', async function (assert) {
		this.server.loadFixtures('tickets');
        let tickets = await this.store.findAll('ticket');
        this.set('newEntities', tickets.firstObject);
        this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		await renderComponent();
		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await AssignToHelper.assignTo.pressEscape();
		assert.dom(AssignToHelper.assignTo.agentGroupItem).doesNotExist();

		await click(AssignToHelper.assignTo.agentGroupTrigger);
		await AssignToHelper.assignTo.pressTab();
		assert.dom(AssignToHelper.assignTo.agentGroupItem).exists({count: 4});

		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
        await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await AssignToHelper.assignTo.pressShiftTab();

		// Get dropdown items using direct DOM querying for reliable indexing
		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		const firstItem = dropdownItems[0];

		assert.dom(firstItem).containsText(this.intl.t('fs.common.none'), 'This displays None button as expected');
    });

	test('Should be able nested dropdown menu ESC key press', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true }));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);

		assert.dom(AssignToHelper.assignTo.basicDDItem).exists()
		.hasTagName('button')
		.hasText('Agent One');

		await AssignToHelper.assignTo.pressEscape1();

    });

	test('Should be able to handle RTL mode from nested dropdown in group and close', async function (assert) {
		this.server.loadFixtures('tickets');
        let tickets = await this.store.findAll('ticket');
        this.set('newEntities', tickets.firstObject);
        this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		stubCurrentUser({ isRtl: true, userData: { privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] } } }); // RTL
		await renderComponent();
        await click(AssignToHelper.assignTo.agentGroupTrigger);
        await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
        await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);

        // Get dropdown items using direct DOM querying for reliable indexing
        const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
        const firstItem = dropdownItems[0];
        const secondItem = dropdownItems[1];

        assert.dom(secondItem).containsText('Agent One', 'This displays Agent One button in nested dropdown menu');
        assert.dom(firstItem).containsText(this.intl.t('fs.common.none'), 'This displays None button as expected');
		await click(secondItem);
		assert.dom(AssignToHelper.assignTo.agentEllipsis).containsText('Agent One', 'This displays Agent One button in nested dropdown menu');
    });

	test('Should be able show tooltip on mouse hover', async function (assert) {
        let tickets = await this.store.findAll('ticket');
        this.set('newEntities', tickets.firstObject);
        this.set('selectedRows', [tickets]);
		this.set('module', 'ticket');

		await renderComponent();
		await AssignToHelper.assignTo.showHoverTooltip();
		await click(AssignToHelper.assignTo.agentGroupTrigger);
		assert.dom(AssignToHelper.assignTo.agentGroupContent).exists();
    });

	test('Should be able to perform bulk actions on assign to button', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const successFlashSpy = spyFlashMessage('success');

		this.server.put("/api/_/tickets/assign_multiple", () => {});

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);

		assert.dom(AssignToHelper.assignTo.basicDDItem).exists()
		.hasTagName('button')
		.hasText('Agent One');

		await click(AssignToHelper.assignTo.basicDDItem);
		assert.ok(successFlashSpy.calledOnce);
    });

	test('Should not be able to perform bulk actions on assign to button', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.bulkAction
		});

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnce);
    });

	test('Should not be able to perform bulk actions on assign to button with multiple ticket', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');
		let tickets = await this.store.findAll('ticket');

		this.set('newEntities', tickets.firstObject);
        this.set('selectedRows', [tickets.firstObject, tickets.firstObject]);

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.bulkActionMultipleTicket
		});

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnce);
    });

	test('Should throw group field error on bulk assign', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.groupField
		}, 400);
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.mandatory_group_field')), 'Bulk Assign failed as expected with group field error');
    });

	test('Should throw agent field error on bulk assign', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.agentField
		}, 400);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.mandatory_agent_field')), 'Bulk Assign failed as expected with agent field error');
    });

	test('Should throw agent_id field error on bulk assign', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.agentID
		}, 400);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.invalid_agent')), 'Bulk Assign failed as expected with agent_id field error');
    });

	test('Should throw group_id field error on bulk assign', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.groupID
		}, 400);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.invalid_group')), 'Bulk Assign failed as expected with group_id field error');
    });

	test('Should throw agent_group field error on bulk assign', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');

		this.server.put("/api/_/tickets/assign_multiple", () => {
			return MOCK_DATA.errors.agentGroup
		}, 400);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnceWithExactly(this.intl.t('fs.tickets.errors.invalid_agent_group')), 'Bulk Assign failed as expected with agent_group field error');
    });

	// FIXME: To be fixed by `@chandra-mouli-E3933`. Not consistent in CI vs local runs.
	skip('Should open and close Assign Filter Component Nested Dropdown', async function (assert) {
		let tickets = await this.store.findAll('ticket');

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true}));
		await renderComponent();

		await click(AssignToHelper.assignTo.agentGroupTrigger);

		await waitUntil(
			() => {
				return document.querySelector(AssignToHelper.assignTo.groupTrigger) ? true : false;
			},
			{ timeout: 2000 }
		);

		await click(document.querySelector(AssignToHelper.assignTo.groupTrigger));

		assert.dom(AssignToHelper.assignTo.nestedAgentGroup).exists({ count: 1 });

		await click(document.querySelector(AssignToHelper.assignTo.groupTrigger));

		assert.dom(AssignToHelper.assignTo.nestedAgentGroup).exists({ count: 0 });
	});

	test('Global workspace selection lists all the agents and groups in dropdown', async function (assert) {
		this.transformData = (agents, groups) => {
			let agent = agents[1];
			set(agent, 'workspace_ids', [1]);

			let group = groups[1];
			set(group, 'workspace_id', 1);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceId', 1);

		let tickets = await this.store.findAll('ticket');
		tickets.forEach(ticket => {
			set(ticket, 'workspaceId', this.workspaceId);
		});

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceId: this.workspaceId}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.groupTab).hasAttribute('data-count', '3', 'All groups are shown since Global workspace is selected');
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '4', 'All agents are shown since Global workspace is selected');
	});


	test('Groups and Agents specific to selected workspace is listed', async function (assert) {
		this.transformData = (agents, groups) => {
			let agent = agents[1];
			set(agent, 'workspace_ids', [2]);

			let group = groups[1];
			set(group, 'workspace_id', 2);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceId', 2);

		let tickets = await this.store.findAll('ticket');
		tickets.forEach(ticket => {
			set(ticket, 'workspaceId', this.workspaceId);
		});

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceId: this.workspaceId}));
		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.groupTab).hasAttribute('data-count', '3', 'Groups belonging to the selected workspace is shown');
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '2', 'Agents belonging to the selected workspace is shown');
	});

	test('Should hide group section when agent only params are set', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, agentOnlyAssignment: true }));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.notOk(AssignToHelper.assignTo.groupTabVisibility, 'Group tab should not be shown when');
	});

	// eslint-disable-next-line qunit/require-expect
	test('Should call external assignment task when agent is assigned', async function (assert) {
		this.server.loadFixtures('tickets');
		setProperties(this, getDefaultProperties());
		setProperties(this, await getComponentProps(this.store, 'ticket', {
			assignToButton: true, externalAssignmentTask: {
				perform: () => {
					assert.ok('External assignment triggered');
				}
			}
		}));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);

		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		const secondItem = dropdownItems[1];

		await click(secondItem);
	});


	/**
	 *  Problem module related test cases
	 */
	test('Should be able to perform bulk actions on assign to button - Problems', async function (assert) {
		this.server.loadFixtures('problems');
		setProperties(this, getDefaultProperties());

		const successFlashSpy = spyFlashMessage('success');

		this.server.put("/api/_/problems/assign-multiple", () => {});

		setProperties(this, await getComponentProps(this.store, 'problem', { assignToButton: true }));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);

		assert.dom(AssignToHelper.assignTo.basicDDItem).exists()
		.hasTagName('button')
		.hasText('Thomas');

		await click(AssignToHelper.assignTo.basicDDItem);
		assert.ok(successFlashSpy.calledOnce);
    });

	test('Should not be able to perform bulk actions on assign to button - Problems', async function (assert) {
		this.server.loadFixtures('problems');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');
		setProperties(this, await getComponentProps(this.store, 'problem', { assignToButton: true}));

		this.server.put("/api/_/problems/assign-multiple", () => {
			return MOCK_DATA.errors.bulkActionProblem
		});

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

        await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
        await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnce);
    });


	/**
	 *  Change module related test cases
	 */
	test('Should be able to perform bulk actions on assign to button - Changes', async function (assert) {
		this.server.loadFixtures('changes');
		setProperties(this, getDefaultProperties());

		const successFlashSpy = spyFlashMessage('success');

		this.server.put("/api/_/changes/assign-multiple", () => {});

		setProperties(this, await getComponentProps(this.store, 'change', { assignToButton: true }));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);

		assert.dom(AssignToHelper.assignTo.basicDDItem).exists()
			.hasTagName('button')
			.hasText('Thomas');

		await click(AssignToHelper.assignTo.basicDDItem);
		assert.ok(successFlashSpy.calledOnce, 'Agent has been assigned successfully');
	});

	test('Should not be able to perform bulk actions on assign to button - Changes', async function (assert) {
		this.server.loadFixtures('changes');
		setProperties(this, getDefaultProperties());

		const dangerFlashSpy = spyFlashMessage('danger');
		setProperties(this, await getComponentProps(this.store, 'change', { assignToButton: true}));

		this.server.put("/api/_/changes/assign-multiple", () => {
			return MOCK_DATA.errors.bulkActionChange
		});

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtn);
		await click(AssignToHelper.assignTo.agentGroupSearchInput);

		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(document.querySelector(AssignToHelper.assignTo.buttonListItem));
		assert.ok(dangerFlashSpy.calledOnce, 'Failed to assign Agent.');
	});

	test('MSP_ENV: Specific workspace selection lists only agents and groups who have access to the workspace', async function (assert) {
		this.transformData = (agents, groups) => {
			let agent = agents[1];
			set(agent, 'workspace_ids', [1, 2, 3, 4]);

			let group = groups[1];
			set(group, 'workspace_id', 4);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceId', 4);

		let tickets = await this.store.findAll('ticket');
		tickets.forEach(ticket => {
			set(ticket, 'workspaceId', this.workspaceId);
		});

		this.set('newEntities', tickets.firstObject);
		this.set('selectedRows', [tickets]);
		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceId: this.workspaceId}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.groupTab).hasAttribute('data-count', '25', 'Group with workspace id 4 is shown');
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '1', 'Agent with workspace ids privilege [1, 2, 3, 4] is shown');
	});

	test('MSP_ENV: Specific workspaces selection should lists only agents who have access to those workspaces in MSP mode with workspaceID args', async function (assert) {
		this.transformData = (agents) => {
			let agent1 = agents[1];
			set(agent1, 'workspace_ids', [2, 3, 4]);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			msp: true,
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceIds', [3, 4]);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceIds: this.workspaceIds}));

		await render(hbs`
			<UiComponents::AssignTo
			  @row							= {{this.newEntities}}
			  @selectedRows					= {{this.selectedRows}}
			  @options						= {{hash canEdit=true module=this.module}}
			  @modulePlural					= {{this.modulePlural}}
			  @searchPlaceholder				= 'fs.common.search_agents_requesters'
			  @assignToButton 				= {{this.assignToButton}}
			  @updateModal					= {{this.updateModal}}
			  @onBulkActionSuccessCallback 	= {{this.onBulkActionSuccessCallback}}
			  @bulkFailedItemsInfo			= {{this.bulkFailedItemsInfo}}
			  @bulkSelectedItems				= {{this.bulkSelectedItems}}
			  @workspaceIds					= {{this.workspaceIds}}
			  @agentOnlyAssignment			= {{this.agentOnlyAssignment}}
			  @externalAssignmentTask			= {{this.externalAssignmentTask}}
			  @showAssignAgentUsingPolicy     = {{this.showAssignAgentUsingPolicy}}
			/>`
		);

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '1', 'Agents who have access to workspaces [3, 4] are shown');
		assert.dom(AssignToHelper.assignTo.groupTab).hasAttribute('data-count', '25', 'All groups are shown since MSP mode is enabled');
	});

	test('MSP_ENV: Specific workspaces selection should lists only agents in a specific group who have access to those workspaces in MSP mode with workspaceID args', async function (assert) {
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			msp: true,
		});
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceIds', [2, 4]);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceIds: this.workspaceIds}));

		await render(hbs`
			<UiComponents::AssignTo
			  @row							= {{this.newEntities}}
			  @selectedRows					= {{this.selectedRows}}
			  @options						= {{hash canEdit=true module=this.module}}
			  @modulePlural					= {{this.modulePlural}}
			  @searchPlaceholder				= 'fs.common.search_agents_requesters'
			  @assignToButton 				= {{this.assignToButton}}
			  @updateModal					= {{this.updateModal}}
			  @onBulkActionSuccessCallback 	= {{this.onBulkActionSuccessCallback}}
			  @bulkFailedItemsInfo			= {{this.bulkFailedItemsInfo}}
			  @bulkSelectedItems				= {{this.bulkSelectedItems}}
			  @workspaceIds					= {{this.workspaceIds}}
			  @agentOnlyAssignment			= {{this.agentOnlyAssignment}}
			  @externalAssignmentTask			= {{this.externalAssignmentTask}}
			  @showAssignAgentUsingPolicy     = {{this.showAssignAgentUsingPolicy}}
			/>`
		);

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
		await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
		await click(AssignToHelper.assignTo.dropdownArrowRight);
		const dropdownItems = document.querySelectorAll(AssignToHelper.assignTo.basicDDItem);
		assert.equal(dropdownItems.length, 1, 'Only agents who have access to workspace_ids 2, 4 in the Capacity Management groups are listed');
	});

	test('MSP_ENV: Global workspace selection lists on all workspaces in MSP mode with workspaceID args', async function (assert) {
		this.transformData = (agents, groups) => {
			let agent = agents[1];
			set(agent, 'workspace_ids', [1, 2, 3, 4]);

			let group = groups[1];
			set(group, 'workspace_id', 4);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		stubCurrentUser({ userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } } });

		set(this, 'workspaceId', 4);

		setProperties(this, await getComponentProps(this.store, 'ticket', { assignToButton: true, workspaceId: this.workspaceId}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.groupTab).hasAttribute('data-count', '25', 'Group with workspace id 4 is shown');
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '1', 'Agent with workspace ids privilege [1, 2, 3, 4] is shown');
	});

	test('MSP_ENV: should show only workspaces the agent can access when MSP skips privilege checks', async function (assert) {
		this.transformData = (agents, groups) => {
			agents.forEach(agent => set(agent, 'workspace_ids', [99]));
			set(agents[1], 'workspace_ids', [10]);
			set(agents[2], 'workspace_ids', [20]);

			groups.forEach(group => set(group, 'workspace_id', 99));
			set(groups[1], 'workspace_id', 10);
			set(groups[2], 'workspace_id', 20);
		};
		this.mockAgentsGroupsApi();

		this.server.loadFixtures('tickets', 'agents_groups');
		this.store.pushPayload({ ...agentGroups });
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		stubCurrentAccount({
			...TEST_ESM_ACCOUNT,
			msp: true,
			isMultiWorkspaceMode: true,
		});
		stubCurrentUser({
			userId: 1,
			workspaceIds: [10, 20],
			userData: { privileged_workspaces: { manage_tickets: [1, 2, 3, 4] } }
		});

		set(this, 'workspaceId', GLOBAL_WORKSPACE_DISPLAY_ID);

		let tickets = await this.store.findAll('ticket');
		tickets.forEach(ticket => {
			set(ticket, 'workspaceId', this.workspaceId);
		});

		setProperties(this, await getComponentProps(this.store, 'ticket', {
			assignToButton: true,
			workspaceId: this.workspaceId,
			skipPrivilegeCheck: true
		}));

		await renderComponent();

		await click(AssignToHelper.assignTo.assignBtnTrigger);
		assert.dom(AssignToHelper.assignTo.agentTab).hasAttribute('data-count', '1', 'Agents filtered by current user workspace access when privilege check is skipped in MSP');
	});

	test('Should apply the assignment policies on selected rows', async function(assert) {
		this.server.loadFixtures('tickets');
		const infoFlashMsg = spyFlashMessage("info");
		setProperties(this, await getComponentProps(this.store, 'ticket', { showAssignAgentUsingPolicy: true }));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await click(AssignToHelper.assignTo.agentTab);
		await AssignToHelper.assignTo.clickAssignUsingPolicyBtn();
		assert.true(infoFlashMsg.calledOnce);
	});

	test('Should throw error while appling the assignment policies on selected rows', async function(assert) {
		this.server.loadFixtures('tickets');
		this.server.put('/api/_/tickets/intelligent-assign-multiple', {}, 500);
		const errorFlashMsg = spyFlashMessage("danger");
		setProperties(this, await getComponentProps(this.store, 'ticket', { showAssignAgentUsingPolicy: true }));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await click(AssignToHelper.assignTo.agentTab);
		await AssignToHelper.assignTo.clickAssignUsingPolicyBtn();
		assert.true(errorFlashMsg.calledOnce);
	})

	test('Should show partial error for a ticket which user dont have access while appling the assignment policies on selected rows', async function(assert) {
		this.server.loadFixtures('tickets');
		this.server.put('/api/_/tickets/intelligent-assign-multiple', { errors: [{ ids: [this.server.db.tickets[0].id] }] }, 207);
		const errorFlashMsg = spyFlashMessage("danger");
		setProperties(this, await getComponentProps(this.store, 'ticket', { showAssignAgentUsingPolicy: true }));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await click(AssignToHelper.assignTo.agentTab);
		await AssignToHelper.assignTo.clickAssignUsingPolicyBtn();
		assert.true(errorFlashMsg.calledOnce);
	});

	test('Should show partial error for multiple tickets which user dont have access while appling the assignment policies on selected rows', async function(assert) {
		this.server.loadFixtures('tickets');
		this.server.put('/api/_/tickets/intelligent-assign-multiple', { errors: [{ ids: [this.server.db.tickets[0].id, this.server.db.tickets[1].id] }] }, 207);
		const errorFlashMsg = spyFlashMessage("danger");
		setProperties(this, await getComponentProps(this.store, 'ticket', { showAssignAgentUsingPolicy: true }));
		await renderComponent();
		await click(AssignToHelper.assignTo.assignBtnTrigger);
		await fillIn(AssignToHelper.assignTo.agentGroupSearchInput, 'Capacity');
    await triggerKeyEvent(AssignToHelper.assignTo.agentGroupSearchInput, 'keyup', 'Enter');
    await click(AssignToHelper.assignTo.dropdownArrowRight);
		await click(AssignToHelper.assignTo.agentTab);
		await AssignToHelper.assignTo.clickAssignUsingPolicyBtn();
		assert.true(errorFlashMsg.calledOnce);
	});
});
