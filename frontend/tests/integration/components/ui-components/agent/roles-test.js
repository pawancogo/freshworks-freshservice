import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";

module('Integration | Component | ui-components/agent/roles', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  test('User can see the roles in the dropdown even it has more than 30 roles', async function(assert) {
    this.server.createList('role', 45, {
      role_type: 2,
      privileges: ["view_contacts", "manage_account", "view_admin"]
    });
    this.server.get('/api/_/roles',async (schema, request) => {
      const itemsPerPage = request.queryParams?.per_page,
        currentPage = request.queryParams?.page;
      let roles = schema.db.roles;
      return {
        roles: roles.slice( (currentPage - 1) * itemsPerPage, currentPage * itemsPerPage)
      }
    });

    this.agent = {
      admin: false,
      avatarUrl: null,
      email: "samplethree@yopmail.com",
      id: 7,
      license_type: undefined,
      name: "Sample Three",
    }
    this.roleFields = [];
    await render(hbs`
      <UiComponents::Agent::Roles
        @agent			=	{{this.agent}}
        @roleFields		=	{{this.roleFields}}
        @excludePlayGodRoles = {{true}}/>`
    );

    await click('[data-test-id="add-condition"]');
    assert.dom('.ember-power-select-option').exists({count: 45});
  });
});
