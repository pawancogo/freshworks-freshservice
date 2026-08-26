import { hbs } from 'ember-cli-htmlbars';
import { module, test } from 'qunit';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import agents from 'freshservice/mirage/fixtures/agents';
import workspaces from 'freshservice/mirage/fixtures/workspaces';

module('Integration | Component | admin/module-workspaces/edit/agents-details/agents-list/details', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    stubCurrentAccount({
      isEsmCloudType: false,
      isFreddyCopilotEnabled: false,
      freddyCopilotLicenseCount: 0,
      freddyCopilotUsedLicenseCount: 0
    });

    stubCurrentUser({
      userId: 1,
      privileges: ['view_agents', 'manage_agents']
    });

    // Set up test data
    this.setProperties({
      agent: agents.find(a => a.email === 'support@freshservice.com'),
      workspaceModel: workspaces.find(w => w.id === 1),
      canViewAgentsGroupsAndRoles: true,
      canEditAgents: true,
      sectionName: 'agent-list',
      isRestrictedWSForUser: false,
      restrictManagerRemoval: false,
      expandIntially: false,
      getWorkspaceAgentsList: { perform: () => {} },
      onAgentRemove: () => {}
    });
  });


  test('Does not hit API on subsequent expands', async function(assert) {
    assert.expect(1);
    
    this.server.get('/api/_/agents/:user_id/get_user_roles_with_scope_of_workspace', () => {
      return {
        member_of: [],
        observer_of: [],
        roles_and_scope: []
      };
    });

    this.server.get('/api/_/agents/:user_id/get_list_of_elevated_and_blocked_permission', () => {
      assert.ok(true, 'API called to fetch elevated and blocked permissions');
      const response = {};
      response[this.workspaceModel.id] = [];
      return response;
    });

    await render(hbs`
      <Admin::ModuleWorkspaces::Edit::AgentsDetails::AgentsList::Details
        @agent={{this.agent}}
        @workspaceModel={{this.workspaceModel}}
        @canViewAgentsGroupsAndRoles={{this.canViewAgentsGroupsAndRoles}}
        @canEditAgents={{this.canEditAgents}}
        @sectionName={{this.sectionName}}
        @isRestrictedWSForUser={{this.isRestrictedWSForUser}}
        @restrictManagerRemoval={{this.restrictManagerRemoval}}
        @expandIntially={{this.expandIntially}}
        @getWorkspaceAgentsList={{this.getWorkspaceAgentsList}}
        @onAgentRemove={{this.onAgentRemove}}
      />
    `);

    // First expand
    await click('[data-test-id="expand-collapse-btn"]');

    // Collapse
    await click('[data-test-id="expand-collapse-btn"]');

    // Second expand
    await click('[data-test-id="expand-collapse-btn"]');
  });
});
