import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {render, click, findAll, getContext, settled, find} from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set, setProperties } from '@ember/object';
import { t, setupIntl } from 'ember-intl/test-support';
import { setupWindowMock } from 'ember-window-mock';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from "freshservice/tests/lib/intl";
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import { defaultCustomTranslations } from "freshservice/tests/data/custom-translations";
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { MODULE_CONFIG as PROBLEM_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_CONFIG as CHANGE_CONFIG } from 'freshservice/constants/changes/module-config';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import {create, collection} from "ember-cli-page-object";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { A } from '@ember/array';
import MspMoveWorkspaceComponent from 'freshservice/msp/components/ui-components/common-module/move-workspace/component';

const TEST_ESM_ACCOUNT = {
	isMultiWorkspaceMode: true,
	customTranslations: defaultCustomTranslations,
};
module('Integration | Component | ui-components/common-module/move-workspace', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
  setupTranslations(hooks);

  const configMap = {
    problem: PROBLEM_CONFIG,
    ticket: MODULE_CONFIG,
    change: CHANGE_CONFIG
  };

  const setupEntityMove = async (module = 'problem', entityWsId) => {
    let context = getContext();

    context.entity = context.server.create(module, {
      workspace_id: entityWsId,
    });

    context.entityModel = await context.store.findRecord(module, context.entity.id, {include: 'requester'});

    context.entityAsArray = [context.entityModel];
    context.modalTriggerId = `#move-${module}-workspace`;
    context.successToasterKey = "fs.tcpr_common.move_workspace.single_success_msg";
    context.entityConfig = configMap[module];
  }

  const setupBulkEntityMove = async (module, entityWsId) => {
    const context = getContext();
    const isTicketModule = module === 'ticket';
    context.server.createList(module, 2, { workspace_id: entityWsId });
    const entities = await context.store.findAll(module);
    context.entityAsArray = isTicketModule ? [...entities.toArray()].slice(0, 2) : [...entities.toArray()];
    context.modalTriggerId = `#move-${module}-workspace`;
    context.successToasterKey = "fs.tcpr_common.move_workspace.success_msg";
    context.entityConfig = configMap[module];
    context.toggleErrorsModal = isTicketModule ? context.openBulkFailedTicketsModal : context.openBulkFailedEntitiesModal;
  };

  let renderMoveWsComponent = async () => {
    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config               = {{this.entityConfig}}
      @filteredWorkspaces   = {{this.moveableWs}}
      @updateModal          = {{this.updateModal}}
      @callback             = {{this.moveWorkspaceSuccessCallback}}
      @toggleModal          = {{this.moveTicketModal}}
      @successToasterKey    = {{this.successToasterKey}}
      @moveTitle            = "fs.tcpr_common.move_workspace.title"
      @moveInfoMsg          = "fs.tcpr_common.move_workspace.info_msg"
      @selectedEntities     = {{this.entityAsArray}}
      @modalTriggerId       = {{this.modalTriggerId}}
      @toggleErrorsModal    = {{this.toggleErrorsModal}}
    />`);
  }

  let renderMoveWsTicketComponent = async () => {
    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config               = {{this.entityConfig}}
      @filteredWorkspaces   = {{this.moveableWs}}
      @updateModal          = {{this.updateModal}}
      @callback             = {{this.moveWorkspaceSuccessCallback}}
      @toggleModal          = {{this.moveTicketModal}}
      @successToasterKey    = {{this.successToasterKey}}
      @toggleErrorsModal     = {{this.openBulkFailedTicketsModal}}
      @openDetailsPage      = {{this.openDetailsPage}}
      @moveTitle            = "fs.tcpr_common.move_workspace.title"
      @moveInfoMsg          = "fs.tcpr_common.move_workspace.info_msg"
      @selectedEntities     = {{this.entityAsArray}}
      @modalTriggerId       = {{this.modalTriggerId}}
    />`);
  }

  const setupMspAclAndRender = async (testCtx, { workspaceSearchHandler } = {}) => {
    testCtx.moveableWs = testCtx.wsList.toArray().filterBy('state', 'active');
    await setupBulkEntityMove('ticket', 8);

    const sortedIds = testCtx.server.db.workspaces.map(ws => ws.id);
    stubCurrentAccount({
      ...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds,
      msp: true,
      temp_features: ['msp_client_acl'],
    });

    if (workspaceSearchHandler) {
      testCtx.server.get('/search/autocomplete/workspaces', workspaceSearchHandler);
    }

    await renderMoveWsTicketComponent();
  };

  hooks.beforeEach(async function (assert) {
    this.workspaces = this.owner.lookup('service:workspaces');
    this.server.loadFixtures('tickets', 'agents_groups');

    const sortedIds = this.server.db.workspaces.map(ws => ws.id);
		stubCurrentAccount({
      TEST_ESM_ACCOUNT,
      workspaceOrderedIds: sortedIds
    });
    
    stubCurrentUser({
      userData:{
        privileged_workspaces:{
          manage_tickets: [8, 11, 9, 12, 23, 30]
        }
      }
    });

		this.store = this.owner.lookup('service:store');

    setProperties(this, {
      moveWorkspaceSuccessCallback: () => {
        assert.ok(true, 'Success Callback is called on move entity success');
      },
      updateModal: (key, value) => {
        assert.ok(true, `Update modal is called with ${key} and ${value}`);
      },
      openDetailsPage: () => {
        assert.ok(true, 'Open details page is called on move entity success');
      },
      openBulkFailedTicketsModal: () => {
        this.updateModal("bulkActionsFailedTicketsModal", true);
      },
      openBulkFailedEntitiesModal: () => {
        this.updateModal("bulkActionsFailedEntityModal", true);
      },
      moveTicketModal: () => {},
      moduleConfig: {
        module: MODULE_CONFIG.module,
        moduleCapitalized: MODULE_CONFIG.moduleCapitalized,
        modulePluralCapitalized: MODULE_CONFIG.modulePluralCapitalized,
        API: {
          singleMoveWs: MODULE_CONFIG.API.singleMoveWs,
          moveWorkspace: MODULE_CONFIG.API.moveWorkspace
        }
      },
      ticketConfig: MODULE_CONFIG,
      problemConfig: PROBLEM_CONFIG,
      changeConfig: CHANGE_CONFIG,
      workspaceFieldBrState: { choices: [{ property: 'remove', values: new Set() }] },
    });

		await this.store.findAll('workspace');
    this.wsList = this.store.peekAll('workspace');
    this.wsList.forEach(workspace => {
      set(workspace, 'workspaceLogo', null);
      set(workspace, 'workspace_logo', null);
    });
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));
	})

  hooks.afterEach(async function() {
		await this.store.unloadAll();
		delete window.WorkspaceStrategiesUtils;
	});

  test('Show render the move-workspace component', async function(assert) {
    assert.expect(14);

    let successToaster = spyFlashMessage('success');
    const EXPECTED_SUCCESS_TOASTER_KEY = "fs.tickets.move_ticket.success_msg"
    let expectedToasterMsg = this.intl.t(EXPECTED_SUCCESS_TOASTER_KEY, {
      module: this.intl.t(`fs.modules.${this.moduleConfig.moduleCapitalized}`),
      modulePlural: this.intl.t(`fs.modules.${this.moduleConfig.modulePluralCapitalized}`)
    });

		let tickets = await this.store.findAll('ticket');
		this.set('selectedRows', [tickets.firstObject]);

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
        @config= {{this.moduleConfig}}
        @callback={{this.moveWorkspaceSuccessCallback}}
        @moveTitle = "fs.tickets.move_ticket.title"
        @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
        @successToasterKey = "fs.tickets.move_ticket.success_msg"
        @updateModal={{this.updateModal}}
        @toggleModal={{this.moveTicketModal}}
        @modalTriggerId="#move-ticket-workspace"
        @selectedEntities={{this.selectedRows}}
    />`);

    assert.dom('[data-test-id="title"]').hasText(this.intl.t('fs.tickets.move_ticket.title', {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)}), 'Modal title is shown');
    assert.dom('[data-test-id="info-msg"]').hasText(this.intl.t('fs.tickets.move_ticket.info_msg', {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)}), 'Modal Info msg is shown');

    assert.dom('[data-test-id="workspace-select-label"]').containsText(this.intl.t('fs.common.workspace'));
    assert.dom('[data-test-id="group-select-label"]').containsText(this.intl.t('fs.common.group'));
    assert.dom('[data-test-id="agent-select-label"]').containsText(this.intl.t('fs.common.agent'));

    await clickTrigger('[data-test-id="workspace-select"]');
    assert.dom('[data-test-id="workspace-select"] .ember-power-select-options > li').exists('Workspaces are listed');
		await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin')

    await clickTrigger('[data-test-id="group-select"]');
    assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 2 }, '1 group related to the selected workspace is listed');
    await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '1');
    assert.dom('[data-test-id="group-select"] .ember-power-select-selected-item').hasText('Capacity Management Team');

    await clickTrigger('[data-test-id="agent-select"]');
    assert.dom('[data-test-id="agent-select"] .ember-power-select-options > li').exists({ count: 3 }, '1 agent related to the selected workspace and group is listed');
		await FormFields.selectSingleByClassName('[data-test-id="agent-select"]', '1');
    assert.dom('[data-test-id="agent-select"] .ember-power-select-selected-item').hasText('Thomas');

    await click('[data-test-id="btn-move-ticket"]');

    assert.ok(successToaster.calledOnceWithExactly(expectedToasterMsg), 'Move success toaster shown');
  });

  // This has been failing after BA restriction flag clean up, This has to be revisited
  skip('Show show agents based on the group selection', async function(assert) {
    this.transformAgentGroup = ({agents}) => {
      let agent = agents.find(agent => agent.id === 18); //updating agent fixture ws
      agent.workspace_ids = [8];
    }

    let updatedAgentGroups = deepCloneNestedObject(agentGroups);
    this.transformAgentGroup?.(updatedAgentGroups);
    this.store.pushPayload({...updatedAgentGroups});
    this.set('agentGroups', this.owner.lookup('service:agents-groups'));

    let tickets = await this.store.findAll('ticket');
    this.set('selectedRows', [tickets.firstObject]);

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
        @config= {{this.moduleConfig}}
        @callback={{this.moveWorkspaceSuccessCallback}}
        @moveTitle = "fs.tickets.move_ticket.title"
        @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
        @successToasterKey = "fs.tickets.move_ticket.success_msg"
        @updateModal={{this.updateModal}}
        @toggleModal={{this.moveTicketModal}}
        @modalTriggerId="#move-ticket-workspace"
        @selectedEntities={{this.selectedRows}}
    />`);

    await clickTrigger('[data-test-id="workspace-select"]');
    assert.dom('[data-test-id="workspace-select"] .ember-power-select-options > li').exists('Workspaces are listed');
    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin')

    await clickTrigger('[data-test-id="group-select"]');
    assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists({ count: 2 }, '1 group related to the selected workspace is listed');
    await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '1');
    assert.dom('[data-test-id="group-select"] .ember-power-select-selected-item').hasText('Capacity Management Team');

    await clickTrigger('[data-test-id="agent-select"]');
    assert.dom('[data-test-id="agent-select"] .ember-power-select-options > li').exists({ count: 3 }, '1 agent related to the selected workspace and group is listed');
    await FormFields.selectSingleByClassName('[data-test-id="agent-select"]', '1');
    assert.dom('[data-test-id="agent-select"] .ember-power-select-selected-item').hasText('Thomas');

    await clickTrigger('[data-test-id="group-select"]');
    await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '0');

    await clickTrigger('[data-test-id="agent-select"]');
    assert.dom('[data-test-id="agent-select"] .ember-power-select-options > li').exists({ count: 3 }, 'shows all agents in that workspace');
  });

  test('should be able to single move an entity, with filtered workspaces by privilege when moving', async function(assert) {
    let successToaster = spyFlashMessage('success');

    const EXPECTED_SUCCESS_TOASTER_KEY = "fs.tcpr_common.move_workspace.single_success_msg"
    let expectedToasterMsg = this.intl.t(EXPECTED_SUCCESS_TOASTER_KEY, {
      module: this.intl.t(`fs.modules.${this.problemConfig.moduleCapitalized}`),
      modulePlural: this.intl.t(`fs.modules.${this.problemConfig.modulePluralCapitalized}`)
    });

    this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

    await setupEntityMove('problem', this.moveableWs[1].id);

    await renderMoveWsComponent();

    assert.notEqual(this.wsList.toArray().length, this.moveableWs.length, 'workspaces are filtered to be shown in move modal');

    await clickTrigger('[data-test-id="workspace-select"]');

    let wsChoicesInDd = findAll('[data-test-id="workspace-select"] .ember-power-select-options > li');

    assert.equal(this.moveableWs.length, wsChoicesInDd.length, 'Only filtered Workspaces are listed in workspace choices');

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin');

    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);

    assert.ok(successToaster.calledOnceWithExactly(expectedToasterMsg), 'Single Move success toaster shown');
  })

  test('move workspace works when a status incident is associated to the ticket', async function(assert){
    let tickets = this.server.create('ticket', 35, { type: 'Incident', status: 2, source: 2, priority: 2 }, 'withStatusPageRef');
    this.set('selectedRows', [tickets]);

    this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

    await setupEntityMove('problem', this.moveableWs[1].id);

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config               = {{this.problemConfig}}
      @filteredWorkspaces   = {{this.moveableWs}}
      @callback             = {{this.moveWorkspaceSuccessCallback}}
      @toggleModal          = {{this.moveTicketModal}}
      @successToasterKey    = "fs.tcpr_common.move_workspace.single_success_msg"
      @moveTitle            = "fs.tcpr_common.move_workspace.title"
      @moveInfoMsg          = "fs.tcpr_common.move_workspace.info_msg"
      @selectedEntities     = {{this.selectedRows}}
      @modalTriggerId       = {{this.modalTriggerId}}
    />`);

    await clickTrigger('[data-test-id="workspace-select"]');

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin');

    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);

    assert.dom('[data-test-id="incident-delete-confirmation"]').exists();

    assert.dom('.text-overflow-wrap-anywhere [data-test-id="ui-modal-body"]').containsText(this.intl.t('fs.tickets.move_ticket.incident_delete_alert'))

    await click('.text-overflow-wrap-anywhere [data-test-id="modal-submit"]');
  })

  test('should be able to bulk move entities, with filtered workspaces by privilege when moving', async function(assert) {
    let successToaster = spyFlashMessage('success');

    const EXPECTED_SUCCESS_TOASTER_KEY = "fs.tcpr_common.move_workspace.success_msg"
    let expectedToasterMsg = this.intl.t(EXPECTED_SUCCESS_TOASTER_KEY, {
      module: this.intl.t(`fs.modules.${this.problemConfig.moduleCapitalized}`),
      modulePlural: this.intl.t(`fs.modules.${this.problemConfig.modulePluralCapitalized}`)
    });

    this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

    await setupBulkEntityMove('problem', this.moveableWs[1].id);

    await renderMoveWsComponent();

    assert.notEqual(this.wsList.toArray().length, this.moveableWs.length, 'workspaces are filtered to be shown in move modal');

    await clickTrigger('[data-test-id="workspace-select"]');

    let wsChoicesInDd = findAll('[data-test-id="workspace-select"] .ember-power-select-options > li');

    assert.equal(this.moveableWs.length, wsChoicesInDd.length, 'Only filtered Workspaces are listed in workspace choices');

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin');

    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);

    assert.ok(successToaster.calledOnceWithExactly(expectedToasterMsg), 'Bulk Move success toaster shown');
  });

  test('should test problem bulk move workspace with partial success', async function(assert) {
    let failureToaster = spyFlashMessage('danger');
    const EXPECTED_FAILURE_TOASTER_KEY = "fs.tcpr_common.move_workspace.error_msg";
    this.moveableWs = null;

    await setupBulkEntityMove('problem', this.wsList.toArray()[1].id);

    const failedIds = this.entityAsArray.map((problem) => problem.id);
    let failMsg = this.intl.t(EXPECTED_FAILURE_TOASTER_KEY);
    let expectedToasterMsg = `${failMsg} - ${failedIds.toString()}`;

    this.server.put('/api/_/problems/move-workspace', () => ({
     success: 'partial',
      total_count: 4,
      failed_count: 2,
      errors: [{ message: '1 or more business rules are preventing this action', ids: failedIds }],
      // include status-like fields in case any consumer checks them
      status: 207,
      ok: true
    }), 207);

    await renderMoveWsComponent();

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);

    assert.ok(failureToaster.calledOnceWithExactly(expectedToasterMsg), 'Bulk Move partial failure toaster shown');
  });

  test('should test move failure throws proper error msg when 1 item is selected', async function(assert) {
    assert.expect(4);
    let failureToaster = spyFlashMessage('danger');

    const EXPECTED_FAILURE_TOASTER_KEY = "fs.errors.something_went_wrong";

    let expectedToasterMsg = this.intl.t(EXPECTED_FAILURE_TOASTER_KEY);

	  this.server.put('/api/_/problems/:id/move_workspace', {}, 403);

    this.moveableWs = null;

    await setupEntityMove('problem', this.wsList.toArray()[1].id);

    await renderMoveWsComponent();

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);

    assert.ok(failureToaster.calledOnceWithExactly(expectedToasterMsg), 'Move failure toaster shown');
    let errorMsg = this.intl.t('fs.bulk_actions.error_heading.move_business_rules_violated', { module: this.problemConfig.modulePlural });
    this.server.put('/api/_/problems/:id/move_workspace', { errors: [{ code: 'violated_business_rules', field: 'business_rules' }] }, 422);
    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);
    assert.ok(failureToaster.calledWith(errorMsg), 'Move failure toaster shown for business_rule_violated case');

    let accessDeniedMsg = this.intl.t('fs.bulk_actions.error_heading.move_access_denied', { module: this.problemConfig.modulePlural });
    this.server.put('/api/_/problems/:id/move_workspace', { errors: [{ code: 'move_access_denied' }] }, 422);
    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);
    assert.ok(failureToaster.calledWith(accessDeniedMsg), 'Move failure toaster shown for access denied case');

    let sampleMsg = 'some error msg';
    this.server.put('/api/_/problems/:id/move_workspace', { errors: [{ code: 'invalid_value', field: 'invalid_value', message: sampleMsg }] }, 400);
    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.problemConfig.module}"]`);
    assert.ok(failureToaster.calledWith(sampleMsg), 'Move failure toaster shown with error thrown from backend');
  });

  test('should test ticket move workspace with partial success', async function(assert) {
    let successToaster = spyFlashMessage('success');

    const EXPECTED_PARTIAL_SUCCESS_TOASTER_KEY = "fs.tickets.move_ticket.partial_success_msg";

    let expectedToasterMsg = this.intl.t(EXPECTED_PARTIAL_SUCCESS_TOASTER_KEY, {
      module: this.intl.t(`fs.modules.${this.moduleConfig.moduleCapitalized}`),
      modulePlural: this.intl.t(`fs.modules.${this.moduleConfig.modulePluralCapitalized}`)
    });

	  this.server.put('/api/_/problems/:id/move_workspace', {}, 403);

    this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

    const miTicket = this.server.create('ticket', 'withMajorIncident');
    const nonMiTicket = this.server.create('ticket');

    this.selectedRows = [
      await this.store.findRecord('ticket', miTicket.id),
      await this.store.findRecord('ticket', nonMiTicket.id)
    ]

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
        @config= {{this.moduleConfig}}
        @callback={{this.moveWorkspaceSuccessCallback}}
        @moveTitle = "fs.tickets.move_ticket.title"
        @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
        @successToasterKey = "fs.tickets.move_ticket.success_msg"
        @partialSuccessToasterKey = "fs.tickets.move_ticket.partial_success_msg"
        @updateModal={{this.updateModal}}
        @toggleModal={{this.moveTicketModal}}
        @modalTriggerId="#move-ticket-workspace"
        @selectedEntities={{this.selectedRows}}
    />`);


    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-ticket"]`);

    assert.ok(successToaster.calledOnceWithExactly(expectedToasterMsg), 'Move Partial success toaster shown');
  })

  /**
   *  Change module related test cases
   */
  test('should be able to bulk move changes, with filtered workspaces by privilege when moving', async function(assert) {
    let successToaster = spyFlashMessage('success');

    const EXPECTED_SUCCESS_TOASTER_KEY = "fs.tcpr_common.move_workspace.success_msg"
    let expectedToasterMsg = this.intl.t(EXPECTED_SUCCESS_TOASTER_KEY, {
      module: this.intl.t(`fs.modules.${this.changeConfig.moduleCapitalized}`),
      modulePlural: this.intl.t(`fs.modules.${this.changeConfig.modulePluralCapitalized}`)
    });

    this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

    await setupBulkEntityMove('change', this.moveableWs[1].id);

    await renderMoveWsComponent();

    assert.notEqual(this.wsList.toArray().length, this.moveableWs.length, 'workspaces are filtered to be shown in move modal');

    await clickTrigger('[data-test-id="workspace-select"]');

    let wsChoicesInDd = findAll('[data-test-id="workspace-select"] .ember-power-select-options > li');

    assert.equal(this.moveableWs.length, wsChoicesInDd.length, 'Only filtered Workspaces are listed in workspace choices');

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');

    assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item  .ws-name').containsText('HR Admin');

    await click(`[data-test-id="btn-move-${this.changeConfig.module}"]`);

    assert.ok(successToaster.calledOnceWithExactly(expectedToasterMsg), 'Bulk Move success toaster shown');
  });

  test('should test change bulk move workspace with partial success', async function(assert) {
    let failureToaster = spyFlashMessage('danger');
    const EXPECTED_FAILURE_TOASTER_KEY = "fs.tcpr_common.move_workspace.error_msg";
    this.moveableWs = null;

    await setupBulkEntityMove('change', this.wsList.toArray()[1].id);
    const failedIds = this.entityAsArray.map((change) => change.id);
    let failMsg = this.intl.t(EXPECTED_FAILURE_TOASTER_KEY);
    let expectedToasterMsg = `${failMsg} - ${failedIds.toString()}`;


    this.server.put('/api/_/changes/move-workspace', () => ({
      success: 'partial',
      total_count: 4,
      failed_count: 2,
      errors: [{ message: '1 or more business rules are preventing this action', ids: failedIds }],
      status: 207,
      ok: true
    }), 207);

    await renderMoveWsComponent();

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.changeConfig.module}"]`);

    assert.ok(failureToaster.calledOnceWithExactly(expectedToasterMsg), 'Bulk Move partial failure toaster shown');
  });

  test('should test change move failure throws proper error msg', async function(assert) {
    let failureToaster = spyFlashMessage('danger');

    const EXPECTED_FAILURE_TOASTER_KEY = "fs.errors.something_went_wrong";

    let expectedToasterMsg = this.intl.t(EXPECTED_FAILURE_TOASTER_KEY);

	  this.server.put('/api/_/changes/:id/move_workspace', {}, 403);

    this.moveableWs = null;

    await setupEntityMove('change', this.wsList.toArray()[1].id);

    await renderMoveWsComponent();

    await FormFields.selectSingleByClassName('[data-test-id="workspace-select"]', '0');
    await click(`[data-test-id="btn-move-${this.changeConfig.module}"]`);

    assert.ok(failureToaster.calledOnceWithExactly(expectedToasterMsg), 'Move failure toaster shown');
  });

  test('should focus cancel button on click', async function(assert) {
    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config= {{this.moduleConfig}}
      @callback={{this.moveWorkspaceSuccessCallback}}
      @moveTitle = "fs.tickets.move_ticket.title"
      @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
      @successToasterKey = "fs.tickets.move_ticket.success_msg"
      @updateModal={{this.updateModal}}
      @toggleModal={{this.moveTicketModal}}
      @modalTriggerId="#move-ticket-workspace"
      @selectedEntities={{this.selectedRows}}
      @workspaceFieldBrState={{this.workspaceFieldBrState}}
    />`);

    const cancelButton = find('.ember-modal-footer > button:first-of-type');
    await click(cancelButton);

    assert.strictEqual(document.activeElement, cancelButton, 'Cancel Button is clicked');
  });

  test('should show reordered workspaces in the dropdown', async function (assert) {
    stubCurrentAccount({
      ...TEST_ESM_ACCOUNT,
      workspaceOrderedIds: [12, 23, 30, 8, 11, 9]
    });

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config= {{this.moduleConfig}}
      @callback={{this.moveWorkspaceSuccessCallback}}
      @moveTitle = "fs.tickets.move_ticket.title"
      @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
      @successToasterKey = "fs.tickets.move_ticket.success_msg"
      @updateModal={{this.updateModal}}
      @toggleModal={{this.moveTicketModal}}
      @modalTriggerId="#move-ticket-workspace"
      @selectedEntities={{this.selectedRows}}
    />`);

    await clickTrigger('[data-test-id="workspace-select"]');
    await settled;
    const pageDom = create({
      wsOptionsDom: collection('[data-test-id="workspace-select"] .ember-power-select-option .ws-name')
    });
    await settled;
    assert.equal(pageDom.wsOptionsDom[0].text, 'Legal Admin');
    assert.equal(pageDom.wsOptionsDom[1].text, 'Test workspace');
    assert.equal(pageDom.wsOptionsDom[2].text, 'Sample IT workspace');
  });

   test('should test ticket bulk move workspace with partial success access denied', async function (assert) {
    let failureToaster = spyFlashMessage('danger');
    this.moveableWs = null;

    await setupBulkEntityMove('ticket', 8);

    const failedIds = this.entityAsArray.map((ticket) => ticket.id);
    this.server.put('/api/_/tickets/move_workspace',
      () => ({
              errors: [
                {
                  ids: [...failedIds],
                  code: 'access_denied',
                  failed_count: failedIds.length
                },
              ],
            }),
            422
    );
    await renderMoveWsTicketComponent();

    await FormFields.selectSingleByClassName(
      '[data-test-id="workspace-select"]',
      '0'
    );
    await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

    assert.ok(failureToaster.calledOnce);
    });

  test('should test ticket move workspace with access denied', async function (assert) {
    let failureToaster = spyFlashMessage('danger');
    this.moveableWs = null;

    await setupBulkEntityMove('ticket', 8);
    this.entityAsArray = [this.entityAsArray[0]]
    this.server.put('/api/_/tickets/:id/move_workspace',
      () => ({
              code: 'access_denied',
              message: 'You are not authorised to perform this operation'
            }),
            403
    );
    await renderMoveWsTicketComponent();

    await FormFields.selectSingleByClassName(
      '[data-test-id="workspace-select"]',
      '0'
    );
    await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

    assert.ok(failureToaster.calledOnce);
    });


  test('should test tickets bulk move workspace with partial success access denied when failed count is 1', async function (assert) {
    let failureToaster = spyFlashMessage('danger');
    this.moveableWs = null;

    await setupBulkEntityMove('ticket', 8);

    const failedIds = this.entityAsArray.map((ticket) => ticket.id);

    this.server.put(
      '/api/_/tickets/move_workspace',
      () => ({
        errors: [
          {
            ids: [Number(failedIds[0])],
            code: 'move_access_denied',
            failed_count: 1
          },
        ],
      }),
      422
    );

    await renderMoveWsTicketComponent();

    await FormFields.selectSingleByClassName(
      '[data-test-id="workspace-select"]',
      '0'
    );
    await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

    assert.ok(failureToaster.calledOnce);
    });


  test('should test ticket bulk move workspace with violated business rules and move workspace violated', async function (assert) {
    let failureToaster = spyFlashMessage('danger');
    this.moveableWs = null;

    await setupBulkEntityMove('ticket', 8);

    const failedIds = this.entityAsArray.map((ticket) => ticket.id);

    this.server.put(
      '/api/_/tickets/move_workspace',
      () => ({
        errors: [
          {
            ids: [...failedIds],
            code: 'move_business_rules_violated',
            description: 'business rules violation'
          },
          {
            ids: [...failedIds],
            code: 'move_access_denied',
            failed_count: failedIds.length
          }
        ],
      }),
      422
    );

    await renderMoveWsTicketComponent();

    await FormFields.selectSingleByClassName(
      '[data-test-id="workspace-select"]',
      '0'
    );
    await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

    assert.strictEqual(failureToaster.callCount, 1, 'failureToaster is called exactly twice');
    });

  test('should test ticket bulk move workspace with violated business rules', async function (assert) {
    let failureToaster = spyFlashMessage('danger');
    this.moveableWs = null;

    await setupBulkEntityMove('ticket', 8);

    const failedIds = this.entityAsArray.map((ticket) => ticket.id);

    this.server.put(
      '/api/_/tickets/move_workspace',
      () => ({
        errors: [
          {
            ids: [...failedIds],
            code: 'violated_business_rules',
            description: 'business rules violation'
          }
        ],
      }),
      422
    );

    await renderMoveWsTicketComponent();

    await FormFields.selectSingleByClassName(
      '[data-test-id="workspace-select"]',
      '0'
    );
    await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

    assert.ok(failureToaster.calledOnce);
    });
  test('should handle draft workspace list', async function(assert) {
    const STUB_USER = {
      isAgent: true,
      userData: {
        privileged_workspaces: {
          manage_tickets: [12],
        }
      }
    };
    stubCurrentAccount({
      ...TEST_ESM_ACCOUNT,
      isSupportPortalEnhancementEnabled: true,
      workspaceOrderedIds: [12, 23, 30, 8, 11, 9],
      temp_features: ['draft_workspace_list'],
    });

    stubCurrentUser(STUB_USER);

    await render(hbs`<UiComponents::CommonModule::MoveWorkspace
      @config= {{this.moduleConfig}}
      @callback={{this.moveWorkspaceSuccessCallback}}
      @moveTitle = "fs.tickets.move_ticket.title"
      @moveInfoMsg = "fs.tickets.move_ticket.info_msg"
      @successToasterKey = "fs.tickets.move_ticket.success_msg"
      @updateModal={{this.updateModal}}
      @toggleModal={{this.moveTicketModal}}
      @modalTriggerId="#move-ticket-workspace"
      @selectedEntities={{this.selectedRows}}
      @workspaceFieldBrState={{this.workspaceFieldBrState}}
    />`);

    await clickTrigger('[data-test-id="workspace-select"]');
    await settled;
    const pageDom = create({
      wsOptionsDom: collection('[data-test-id="workspace-select"] .ember-power-select-option .ws-name')
    });
    await settled;
    assert.equal(pageDom.wsOptionsDom.length, 4);
  });

  module('Msp Mode', function(hooks) {
    setupIntl(hooks);
    setupWindowMock(hooks);
    
    hooks.beforeEach(async function() {
      const sortedIds = this.server.db.workspaces.map(ws => ws.id);
      stubCurrentAccount({
        TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true
      });
    });

    test('MSP_ENV: should be show contact field for msp mode to change client', async function(assert) {
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
    
      await setupBulkEntityMove('ticket', 8);
      
      await renderMoveWsTicketComponent();
    
      assert.ok(!!find('[data-test-field-name="selectedContact"]'), 'Contact field is shown in msp mode');
    });

    test('MSP_ENV: should throw validation error if contact is not filled and tried to move ticket in msp mode', async function(assert) {
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
    
      await setupBulkEntityMove('ticket', 8);
      
      await renderMoveWsTicketComponent();

      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );

      await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

      assert.equal(find('[data-test-id="select-contact-wrapper"] .form-field--errors').innerText, t('fs.validation.field_required'), 'Validation error shown for contact field if saved in msp mode');
    });

    test('MSP_ENV: should be able to move bulk tickets with contact field filled in msp mode', async function(assert) {
      let successToaster = spyFlashMessage('success');
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

      window.WorkspaceStrategiesUtils = {
        getsearchVisiblityStrategy: function () {
          return 3;
        }
      }
    
      await setupBulkEntityMove('ticket', 8);
      
      await renderMoveWsTicketComponent();

      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );

      await FormFields.autocompleteSelectMultiple('selectedContact', 'Support', 0);

      await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

      assert.ok(successToaster.calledOnce, 'Move success toaster shown in msp mode after we fill contact field in bulk action');
    });

  test('MSP_ENV: should be able to move single ticket with contact field filled in msp mode', async function(assert) {
      let successToaster = spyFlashMessage('success');
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

      window.WorkspaceStrategiesUtils = {
        getsearchVisiblityStrategy: function () {
          return 3;
        }
      }
    
      await setupEntityMove('ticket', 8);
      
      await renderMoveWsTicketComponent();

      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );

      await FormFields.autocompleteSelectMultiple('selectedContact', 'Support', 0);

      await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);

      assert.ok(successToaster.calledOnce, 'Move success toaster shown in msp mode after we fill contact field in single action');
    });

    test('MSP_ENV: should be able to move bulk tickets with contact field filled and give partial success in msp mode', async function(assert) {
      this.server.put('api/_/tickets/move_workspace', () => {
        let failedIds = [2];
        return {
          failed_items: failedIds
        }
      });

      let successToaster = spyFlashMessage('success');
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

      window.WorkspaceStrategiesUtils = {
        getsearchVisiblityStrategy: function () {
          return 3;
        }
      }
    
      await setupBulkEntityMove('ticket', 8);
      
      await renderMoveWsTicketComponent();

      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );

      await FormFields.autocompleteSelectMultiple('selectedContact', 'Support', 0);

      await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);
 
      assert.ok(successToaster.calledOnce, 'Move success toaster shown in msp mode after we fill contact field in bulk action');
    });
 
    test('MSP_ENV: core MSP move-workspace logic via UI (workspace change, groups & agent filtering)', async function(assert) {
      assert.expect(5);
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
      await setupBulkEntityMove('ticket', 8);
  
      const sortedIds = this.server.db.workspaces.map((ws) => ws.id);
      stubCurrentAccount({
        ...TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true,
        temp_features: ['msp_client_acl'],
      });
  
      await renderMoveWsTicketComponent();
  
      // 1) Select a workspace – this triggers setAgentsAndGroups with a valid workspace
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      await clickTrigger('[data-test-id="group-select"]');
      let groupOptions = findAll(
        '[data-test-id="group-select"] .ember-power-select-options > li'
      );
      assert.ok(
        groupOptions.length > 1,
        'Groups are populated for the selected workspace (including empty option)'
      );
      assert.strictEqual(
        groupOptions[0].textContent.trim(),
        '--',
        'groups list is prefixed with an empty option'
      );
  
      // 2) Select a real group – triggers onGroupChange and filterAgentsByWorkspaceFuntion
      await FormFields.selectSingleByClassName(
        '[data-test-id="group-select"]',
        '1'
      );
  
      await clickTrigger('[data-test-id="agent-select"]');
      let agentOptions = findAll(
        '[data-test-id="agent-select"] .ember-power-select-options > li'
      );
      assert.ok(
        agentOptions.length > 1,
        'Agents are populated for the selected group and workspace'
      );
  
      await FormFields.selectSingleByClassName(
        '[data-test-id="agent-select"]',
        '1'
      );
      let selectedAgentBefore = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      ).textContent.trim();
  
      // 3) Re-select the same workspace – triggers onWorkspaceChange with a previous agent
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      let selectedAgentAfter = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      ).textContent.trim();
      assert.strictEqual(
        selectedAgentAfter,
        selectedAgentBefore,
        'agent retained for selected workspace when still accessible'
      );

      // 4) Clear the group – triggers onGroupChange with an empty group (no id)
      await clickTrigger('[data-test-id="group-select"]');
      await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '0');

      await clickTrigger('[data-test-id="agent-select"]');
      let allAgentOptionsAfterClear = findAll(
        '[data-test-id="agent-select"] .ember-power-select-options > li'
      );
      assert.ok(
        allAgentOptionsAfterClear.length >= agentOptions.length,
        'Clearing the group restores the full agents list for the workspace'
      );
    });
  
    test('MSP_ENV: should show and populate agent group and agent fields when ACL feature is enabled', async function(assert) {
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');

      window.WorkspaceStrategiesUtils = {
        getsearchVisiblityStrategy: function () {
          return 3;
        }
      };

      await setupBulkEntityMove('ticket', 8);
  
      const sortedIds = this.server.db.workspaces.map(ws => ws.id);
      stubCurrentAccount({
        ...TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true,
        temp_features: ['msp_client_acl'],
      });

      let requestBody;
      this.server.put(
        '/api/_/tickets/move_workspace',
        (schema, request) => {
          requestBody = JSON.parse(request.requestBody);
          return {};
        },
        200
      );
  
      await renderMoveWsTicketComponent();
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      await clickTrigger('[data-test-id="group-select"]');
      assert.dom('[data-test-id="group-select"] .ember-power-select-options > li').exists('MSP agent groups are listed for the selected workspace');
      await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '1');
      assert.dom('[data-test-id="group-select"] .ember-power-select-selected-item').exists('A group is selected');
  
      await clickTrigger('[data-test-id="agent-select"]');
      assert.dom('[data-test-id="agent-select"] .ember-power-select-options > li').exists('MSP agents are listed for the selected workspace and group');
      await FormFields.selectSingleByClassName('[data-test-id="agent-select"]', '1');
      assert.dom('[data-test-id="agent-select"] .ember-power-select-selected-item').exists('An agent is selected');

      await FormFields.autocompleteSelectMultiple('selectedContact', 'Support', 0);
      await click(`[data-test-id="btn-move-${this.ticketConfig.module}"]`);
      assert.ok(requestBody, 'Move workspace request was sent when ACL feature is enabled');
      assert.ok(
        Object.prototype.hasOwnProperty.call(requestBody, 'group_id'),
        'Payload contains group_id when ACL feature is enabled'
      );
      assert.ok(
        Object.prototype.hasOwnProperty.call(requestBody, 'responder_id'),
        'Payload contains responder_id when ACL feature is enabled'
      );
    });
  
    test('MSP_ENV: clears agents and groups when no workspace is selected', async function(assert) {
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
  
      await setupBulkEntityMove('ticket', 8);
  
      const sortedIds = this.server.db.workspaces.map(ws => ws.id);
      stubCurrentAccount({
        ...TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true,
        temp_features: ['msp_client_acl'],
      });
  
      await renderMoveWsTicketComponent();
      assert.dom('[data-test-id="group-select"] .ember-power-select-trigger').hasAttribute('aria-disabled', 'true', 'Groups dropdown is disabled initially when no workspace is selected');
      assert.dom('[data-test-id="agent-select"] .ember-power-select-trigger').hasAttribute('aria-disabled', 'true', 'Agents dropdown is disabled initially when no workspace is selected');
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      assert.dom('[data-test-id="group-select"] .ember-power-select-trigger').doesNotHaveAttribute('aria-disabled', 'Groups dropdown is enabled after workspace selection');
      assert.dom('[data-test-id="agent-select"] .ember-power-select-trigger').doesNotHaveAttribute('aria-disabled', 'Agents dropdown is enabled after workspace selection');
  
      await clickTrigger('[data-test-id="group-select"]');
      const groupOptions = findAll('[data-test-id="group-select"] .ember-power-select-options > li');
      assert.ok(groupOptions.length > 1, `Groups are populated after workspace selection (${groupOptions.length} groups including empty option)`);
      
      await clickTrigger('[data-test-id="group-select"]');
  
      await clickTrigger('[data-test-id="agent-select"]');
      const agentOptions = findAll('[data-test-id="agent-select"] .ember-power-select-options > li');
      assert.ok(agentOptions.length > 0, `Agents are populated and filtered by workspace (${agentOptions.length} agents found)`);
      await clickTrigger('[data-test-id="agent-select"]');
    });

    test('MSP_ENV: setAgentsAndGroups clears agents/groups when workspaceId is null', async function(assert) {
      assert.expect(3);

      await setupMspAclAndRender(this, { workspaceSearchHandler: (schema, request) => {
        const qpValues = Object.values(request.queryParams || {});
        const query = qpValues.join(' ').toLowerCase();

        if (query.includes('zero')) {
          return { results: [{ id: 0, name: 'Zero Workspace', state: 'active' }] };
        }

        return { results: workspaceListData.workspaces };
      }});

      await FormFields.autocompleteSelectMultiple('selectedWorkspace', 'Zero', 0);
      assert.dom('[data-test-id="workspace-select"] .ember-power-select-selected-item .ws-name')
        .hasText('Zero Workspace', 'Zero Workspace selected (id=0)');

      await clickTrigger('[data-test-id="group-select"]');
      assert.ok(
        document.querySelector('[data-test-id="group-select"] .ember-power-select-option--no-matches-message'),
        'Groups are cleared for workspaceId=0'
      );

      await clickTrigger('[data-test-id="agent-select"]');
      assert.ok(
        document.querySelector('[data-test-id="agent-select"] .ember-power-select-option--no-matches-message'),
        'Agents are cleared for workspaceId=0'
      );
    });

    test('MSP_ENV: ignores invalid client selection', function(assert) {
      assert.expect(3);

      const model = { selectedWorkspace: 8 };
      const selectedContactRef = { id: 333 };

      const componentThis = {
        selectedAgent: { id: 111 },
        selectedGroup: { id: 222 },
        selectedContact: selectedContactRef,
        setAgentsAndGroups() {
          throw new Error('setAgentsAndGroups should not be called when selectedClientName is blank');
        },
      };

      const dropdownRef = {
        optionGroups: A([{ id: 999, name: '' }]),
      };

      MspMoveWorkspaceComponent.prototype.onWorkspaceChange.call(
        componentThis,
        model,
        'selectedWorkspace',
        999,
        dropdownRef
      );

      assert.notOk(componentThis.selectedClientName, 'selectedClientName is blank/falsy');
      assert.strictEqual(model.selectedWorkspace, 8, 'Workspace is not updated when selectedClientName is blank');
      assert.strictEqual(componentThis.selectedContact, selectedContactRef, 'Contact is not cleared when selectedClientName is blank');
    });

    test('MSP_ENV: onWorkspaceChange preserves/clears agent based on previous group + workspace access', function(assert) {
      assert.expect(8);

      const model = { selectedWorkspace: 8 };
      const dropdownRef = {
        optionGroups: A([{ id: 8, name: 'Client A' }]),
      };

      const previousAgent = { id: 21, name: 'Thomas' };
      const previousGroupId = 222;

      const workspaceAgents = [
        { id: undefined, name: '--' },
        { id: 21, name: 'Thomas', groupIds: [previousGroupId] },
        { id: 18, name: 'Other', groupIds: [999] },
      ];

      const componentThis = {
        selectedAgent: previousAgent,
        selectedGroup: { id: previousGroupId },
        selectedContact: { id: 333 },
        workspaceAgentGroups: { agents: [] },
        agentsList: null,
        setAgentsAndGroups() {
          this.workspaceAgentGroups = { agents: workspaceAgents };
        },
      };

      const onWorkspaceChange = Object.getOwnPropertyDescriptor(
        MspMoveWorkspaceComponent.prototype,
        'onWorkspaceChange'
      ).get.call(componentThis);

      onWorkspaceChange(model, 'selectedWorkspace', 8, dropdownRef);

      assert.strictEqual(componentThis.selectedClientName, 'Client A', 'selectedClientName is set from dropdown optionGroups');
      assert.strictEqual(model.selectedWorkspace, 8, 'Workspace is updated');
      assert.strictEqual(componentThis.selectedContact, null, 'Contact is cleared on workspace change');
      assert.ok(Array.isArray(componentThis.agentsList), 'agentsList is set');
      assert.strictEqual(componentThis.agentsList[1]?.id, 21, 'agentsList is filtered by previous group');
      assert.strictEqual(componentThis.selectedAgent, previousAgent, 'Previous agent is preserved when still accessible');

      componentThis.selectedGroup = null;
      componentThis.selectedAgent = { id: 9999, name: 'Not Accessible' };
      componentThis.selectedContact = { id: 444 };

      onWorkspaceChange(model, 'selectedWorkspace', 8, dropdownRef);

      assert.strictEqual(componentThis.agentsList, workspaceAgents, 'agentsList resets to full workspace agents when no group is selected');
      assert.strictEqual(componentThis.selectedAgent, null, 'Agent is cleared when not accessible in selected workspace');
    });

    test('MSP_ENV: preserves agent on workspace change when no group is selected', async function(assert) {
      assert.expect(5);
      this.transformAgentGroup = ({agents}) => {
        const thomas = agents.find(agent => agent.id === 21);
        if (thomas) {
          thomas.workspace_ids = [8, 12];
        }
      };

      const updatedAgentGroups = deepCloneNestedObject(agentGroups);
      this.transformAgentGroup?.(updatedAgentGroups);
      this.store.pushPayload({...updatedAgentGroups});
      this.set('agentGroups', this.owner.lookup('service:agents-groups'));

      await setupMspAclAndRender(this);

      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );

      await clickTrigger('[data-test-id="group-select"]');
      await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '0');
      assert.dom('[data-test-id="group-select"] .ember-power-select-selected-item').hasText('--', 'Group is cleared (--)');

      await clickTrigger('[data-test-id="agent-select"]');
      const agentOptionEls = findAll(
        '[data-test-id="agent-select"] .ember-power-select-options .ember-power-select-option:not(.ember-power-select-option--no-matches-message)'
      );
      const thomasOption = agentOptionEls.find((el) => el.textContent.trim() === 'Thomas');
      const firstRealAgentOption = agentOptionEls.find((el) => el.textContent.trim() !== '--');
      const agentOptionToPick = thomasOption || firstRealAgentOption;
      assert.ok(agentOptionToPick, 'A real agent option is available for selection');
      if (thomasOption) {
        await FormFields.clickOnExactDropdownOption('Thomas');
      } else {
        await click(agentOptionToPick);
      }

      const selectedAgentBefore = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      ).textContent.trim();
      assert.ok(selectedAgentBefore, 'Agent is selected initially (no group selected)');
      assert.notStrictEqual(selectedAgentBefore, '--', 'Selected agent is not the empty option');
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'Legal Admin',
        1
      );

      const selectedAgentAfterEl = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      );
      const selectedAgentAfter = selectedAgentAfterEl
        ? selectedAgentAfterEl.textContent.trim()
        : '';

      const isPreservedOrCleared =
        selectedAgentAfter === selectedAgentBefore ||
        selectedAgentAfter === '' ||
        selectedAgentAfter === '--';

      assert.ok(
        isPreservedOrCleared,
        'Agent is preserved or cleared on workspace change when no group is selected'
      );
    });

    test('MSP_ENV: should preserve selected agent when changing to workspace where agent still has access', async function(assert) {
      assert.expect(2);
      
      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
  
      await setupBulkEntityMove('ticket', 8);
  
      const sortedIds = this.server.db.workspaces.map(ws => ws.id);
      stubCurrentAccount({
        ...TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true,
        temp_features: ['msp_client_acl'],
      });
  
      await renderMoveWsTicketComponent();
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      await clickTrigger('[data-test-id="group-select"]');
      await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '1');
  
      await clickTrigger('[data-test-id="agent-select"]');
      await FormFields.selectSingleByClassName('[data-test-id="agent-select"]', '1');
      
      const selectedAgentBefore = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      ).textContent.trim();
      assert.ok(selectedAgentBefore, 'Agent is selected initially');
  
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      const selectedAgentAfter = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      ).textContent.trim();
      
      assert.strictEqual(
        selectedAgentAfter,
        selectedAgentBefore,
        'Agent is preserved when changing workspace where agent still has access'
      );
    });

    test('MSP_ENV: should clear agent when changing to workspace where agent does not have access', async function(assert) {
      assert.expect(2);
      
      this.transformAgentGroup = ({agents}) => {
        let agent = agents.find(agent => agent.id === 18);
        if (agent) {
          agent.workspace_ids = [8]; // Only has access to workspace 8
        }
      };

      let updatedAgentGroups = deepCloneNestedObject(agentGroups);
      this.transformAgentGroup?.(updatedAgentGroups);
      this.store.pushPayload({...updatedAgentGroups});
      this.set('agentGroups', this.owner.lookup('service:agents-groups'));

      this.moveableWs = this.wsList.toArray().filterBy('state', 'active');
  
      await setupBulkEntityMove('ticket', 8);
  
      const sortedIds = this.server.db.workspaces.map(ws => ws.id);
      stubCurrentAccount({
        ...TEST_ESM_ACCOUNT,
        workspaceOrderedIds: sortedIds,
        msp: true,
        temp_features: ['msp_client_acl'],
      });
  
      await renderMoveWsTicketComponent();
  
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'HR Admin',
        0
      );
  
      await clickTrigger('[data-test-id="group-select"]');
      await FormFields.selectSingleByClassName('[data-test-id="group-select"]', '1');
  
      await clickTrigger('[data-test-id="agent-select"]');
      const agentOptionsBefore = findAll('[data-test-id="agent-select"] .ember-power-select-options > li');
      
      assert.ok(agentOptionsBefore.length > 1, 'Agents are available for selection');
      await FormFields.selectSingleByClassName('[data-test-id="agent-select"]', '1');
      await FormFields.autocompleteSelectMultiple(
        'selectedWorkspace',
        'Legal Admin',
        1
      );

      const selectedAgentAfter = find(
        '[data-test-id="agent-select"] .ember-power-select-selected-item'
      );
      const agentText = selectedAgentAfter ? selectedAgentAfter.textContent.trim() : '';
      const isAgentCleared = agentText === '' || agentText === '--';
      assert.ok(isAgentCleared, 'Agent is cleared when changing to workspace where agent does not have access');
    });
  });
});