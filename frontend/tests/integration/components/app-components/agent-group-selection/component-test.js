import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

const SELECTOR = {
  groupSelection: '[data-test-id="group-selection"]',
  groupSelectionTrigger: '[data-test-id="group-selection"] .ember-power-select-trigger',
  agentSelection: '[data-test-id="agent-selection"]',
  agentSelectionTrigger: '[data-test-id="agent-selection"] .ember-power-select-trigger',
  agentGroupSelection: '[data-test-id="agent-group-selection"]'
}

module('Integration | Component | app-components/agent-group-selection', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.set('groupId', null);
    this.set('agentId', null);
    this.set('onGroupChange', (group) => {
      this.set('groupId', group?.id);
    });
    this.set('onAgentChange', (agent) => {
      this.set('agentId', agent?.id);
    });

    this.store = this.owner.lookup('service:store');
    this.agentsGroupsService = this.owner.lookup('service:agents-groups');
    await this.store.findAll('workspace');
    await this.agentsGroupsService.taskInstance;
  });

  test('it renders', async function (assert) {
    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);

    assert.dom(SELECTOR.agentGroupSelection).exists();
    assert.dom(SELECTOR.groupSelection).exists();
    assert.dom(SELECTOR.agentSelection).exists();
  });

  test('it displays all groups when no agent is selected', async function (assert) {
    this.set('selectedWorkspaceId', "23");
    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);
    await click(SELECTOR.groupSelection + ' .ember-power-select-trigger');
    assert.dom(SELECTOR.groupSelection + ' .ember-power-select-option').exists({ count: 25 }, 'All groups are displayed');
  });

  test('it filters groups based on selected agent', async function (assert) {
    this.set('selectedWorkspaceId', "8");
    this.set('agentId', "17");
    const group = await this.store.peekRecord('group', 9);
    group.set('agentIds', ["17"]);

    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);

    await click(SELECTOR.groupSelectionTrigger);
    assert.dom(SELECTOR.groupSelection + ' .ember-power-select-option').exists({ count: 1 }, 'Only one group is displayed for the selected agent');
  });

  test('it filters agents based on selected group', async function (assert) {
    this.set('groupId', "9");

    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);

    await click(SELECTOR.agentSelectionTrigger);
    assert.dom(SELECTOR.agentSelection + ' .ember-power-select-option').exists({ count: 4 }, 'The correct number of agents are displayed for the selected group');
  });

  test('it handles group selection', async function (assert) {
    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);

    await click(SELECTOR.groupSelectionTrigger);
    await click(SELECTOR.groupSelection + ' .ember-power-select-option:nth-child(1)');
    assert.equal(this.groupId, 9, 'Group selection is handled correctly');
  });

  test('it handles agent selection', async function (assert) {
    await render(hbs`
      <AppComponents::AgentGroupSelection
        @groupId={{this.groupId}}
        @agentId={{this.agentId}}
        @selectedWorkspaceId={{this.selectedWorkspaceId}}
        @onGroupChange={{this.onGroupChange}}
        @onAgentChange={{this.onAgentChange}}
      />
    `);

    await click(SELECTOR.agentSelectionTrigger);
    await click(SELECTOR.agentSelection + ' .ember-power-select-option:nth-child(1)');
    assert.equal(this.agentId, 1, 'Agent selection is handled correctly');
  });
});
