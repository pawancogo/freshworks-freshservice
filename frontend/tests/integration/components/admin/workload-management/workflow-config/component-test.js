import workflowConfig from 'freshservice/tests/pages/components/module-workloads/workflow-config';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account"; 
import { TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';

const WORKLOAD_SETTINGS_WITH_WORKFLOW_DISABLED = {
  "enabled": true,
  "workload_settings": {
    "allocation_levels": {
      "low_workload": {
        "percentage": 80,
        "inclusive": false
      },
      "high_workload": {
        "percentage": 100,
        "inclusive": false
      }
    }
  }
}
const WORKLOAD_SETTINGS_WITH_WORKFLOWS = {
  "enabled": true,
  "workload_settings": {
    "allocation_levels": {
      "low_workload": {
        "percentage": 80,
        "inclusive": false
      },
      "high_workload": {
        "percentage": 100,
        "inclusive": false
      }
    },
    "workflow_mappings": [
      {
        "id": 162,
        "type": "task_ticket",
        "status": 1
      },
      {
        "id": 163,
        "type": "task_problem",
        "status": 1
      },
      {
        "id": 164,
        "type": "task_change",
        "status": 1
      },
      {
        "id": 165,
        "type": "ticket",
        "status": 1
      }
    ]
  }
}

const TEST_ACCOUNT = {
  isSingleWsMode: true,
	features: ['itil_modules']
};

module('Integration | Component | admin/workload-management/workflow-config', function (hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
  setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		this.server.create('workspace', 'asPrimaryWs', 'asNonDeletable', { agents: agentsGroups['agents'], template_type: TEMPLATE_TYPES.it });
		this.server.create('workspace', 'asGlobalWs', 'asNonDeletable', {agents: agentsGroups['agents']});
		this.store.pushPayload({'workspaces': this.server.db.workspaces});
	});

  test('it should render worflow config section', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOW_DISABLED);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    assert.ok(workflowConfig.addTaskWorkflowPresence);
    assert.ok(workflowConfig.addTicketWorkflowPresence);
    assert.ok(workflowConfig.addProblemWorkflowPresence);
    assert.ok(workflowConfig.addChangeWorkflowPresence);
    assert.ok(workflowConfig.addReleaseWorkflowPresence);
  });

  test('it should open and close task popup', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.taskWorkflowPopup();
    assert.equal(workflowConfig.modalTitle, this.intl.t('fs.workload.task_workflow_popup_title'));
    assert.equal(workflowConfig.modalSubtitle, this.intl.t('fs.workload.task_workflow_popup_subtitle'));
    assert.ok(workflowConfig.changeTaskCheckboxPresence, 'Change checkbox exists');
    assert.ok(workflowConfig.releaseTaskCheckboxPresence, 'Release checkbox exists');
    assert.ok(workflowConfig.problemTaskCheckboxPresence, 'Problem checkbox exists');
    assert.ok(workflowConfig.ticketTaskCheckboxPresence, 'Ticket checkbox exists');
    await workflowConfig.cancelPopupModal();
  });

  test('it should toggle task worflow checkbox and should verify the label', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.taskWorkflowPopup();
    await workflowConfig.releaseCheckbox();
    assert.equal(workflowConfig.taskPopupSubmitBtn, this.intl.t('fs.common.activate'));
    await workflowConfig.problemCheckbox();
    assert.equal(workflowConfig.problemCheckboxStatus, false);
    assert.equal(workflowConfig.releaseCheckboxStatus, true);
    assert.equal(workflowConfig.taskPopupSubmitBtn, this.intl.t('fs.common.update'));
    await workflowConfig.taskPopupSubmit();
  });

  test('it should toggle task worflow checkbox and remove if exists', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.taskWorkflowPopup();
    await workflowConfig.releaseCheckbox();
    await workflowConfig.releaseCheckbox();
    assert.equal(workflowConfig.releaseCheckboxStatus, false);
    await workflowConfig.problemCheckbox();
    await workflowConfig.problemCheckbox();
    assert.equal(workflowConfig.problemCheckboxStatus, true);
  });

  test('it should open workflow in admin settings', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.openTaskWorkflow();
    assert.ok('Task worfklow opened');
    await workflowConfig.openTicketWorkflow();
    assert.ok('Ticket worfklow opened');
  });

  test('it should toggle task workflow state', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.taskToggle();
    assert.equal(workflowConfig.taskSubtext, this.intl.t('fs.workload.deactivated_workflows'));
    await workflowConfig.taskToggle();
    assert.ok(workflowConfig.taskSubtext.includes('activated'));
  });

  test('it should toggle TCPR workflow state', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.ticketToggle();
    assert.equal(workflowConfig.ticketSubtext, this.intl.t('fs.workload.deactivated_workflow'));
    await workflowConfig.ticketToggle();
    assert.equal(workflowConfig.ticketSubtext, this.intl.t('fs.workload.workflow_switch_tooltips.activated_state'));
  });

  test('it should create a new TCPR worfklow', async function (assert) {
    this.set('workloadSettings', WORKLOAD_SETTINGS_WITH_WORKFLOWS);
    await render(hbs`<Admin::WorkloadManagement::WorkflowConfig @workloadSettings={{this.workloadSettings}} />`);
    await workflowConfig.addProblemWorkflow();
    assert.equal(workflowConfig.problemSubtext, this.intl.t('fs.workload.deactivated_workflow'));
  });
});
