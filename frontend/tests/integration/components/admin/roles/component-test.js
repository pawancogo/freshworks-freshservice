import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { findAll } from '@ember/test-helpers';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupKbase } from 'freshservice/tests/lib/test-helpers/setup-kbase';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import ROLE_FIXTURES from 'freshservice/mirage/fixtures/roles';
import RolePage from 'freshservice/tests/pages/components/admin/roles/roles';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const TEST_USER = {
  privileges: ['manage_roles'],
};

module('Integration | Component | admin | roles', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    setupKbase((k) => k, (k) => k);
    stubCurrentUser(TEST_USER);
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
    setProperties(this, {
      store: this.owner.lookup('service:store'),
      sinon: getSinonContext(),
      currentUser: this.owner.lookup('service:current-user'),
    });

    let router = this.owner.lookup("router:main");
    router.currentRoute = {
      queryParams: {},
    };
    router.setupRouter();
    this.server.loadFixtures('roles');
  });

  hooks.afterEach(async function () {
    this.owner.destroy('service:current-user');
  });

  test('Should render a role item in the list with proper "name,desc,agent_count & 3 action(edit/clone/delete) buttons"', async function (assert) {
    stubCurrentUser({ privileges: ['manage_roles', 'view_agents'] });
    await render(hbs`<Admin::Roles />`);

    const ADMIN_ROLE_DATA = ROLE_FIXTURES.find(({ role_type }) => role_type === 1);
    const renderedAdminRole = RolePage.roles.toArray().find((elem) => elem.isAdminRole);
    assert.equal(renderedAdminRole.name, ADMIN_ROLE_DATA.name, "First admin role name should match");
    assert.equal(renderedAdminRole.description, ADMIN_ROLE_DATA.description, "First admin role description should match");
    assert.equal(renderedAdminRole.agentsCount, `${ADMIN_ROLE_DATA.user_count} ${this.intl.t('fs.common.agents')}`, "Agents count should match");
    assert.equal(renderedAdminRole.actions.length, 1, "Action count should be 1");
  });

  test('Should show agents list in the modal on agents count click', async function (assert) {
    stubCurrentUser({ privileges: ['manage_roles', 'view_agents'] });
    await render(hbs`<Admin::Roles />`);

    await RolePage.roles[0].clickAgentsCount();

    assert.equal(RolePage.agentsListModal.title, `${this.intl.t('fs.common.agents')} (${ROLE_FIXTURES[0].user_count})`, "Modal title should match");
    assert.equal(RolePage.agentsListModal.roleName, ROLE_FIXTURES[0].name, "Role name should match");
    assert.ok(RolePage.agentsListModal.agents.length > 0, "Agents name list count should be greater than zero");
  });

  test('Should delete a role after confirmation', async function (assert) {
    const successFlash = spyFlashMessage('success');
    await render(hbs`<Admin::Roles />`);

    const renderedAdminRole = RolePage.roles.toArray().filter((elem) => elem.isAdminRole)[2];
    await renderedAdminRole.actions[2].click();

    assert.ok(RolePage.deleteModal.isVisible, "Delete confirmation modal was visible");

    await RolePage.deleteModal.confirmDelete();

    const ADMIN_ROLE_DATA = ROLE_FIXTURES.filter(({ role_type }) => role_type === 1)[2];
    assert.ok(
      successFlash.calledOnceWithExactly(this.intl.t('fs.roles.delete_success_msg', { name: ADMIN_ROLE_DATA.name })),
      "Proper success message was shown"
    );
  });

  test('Should not show agent count if user does not have view_agents privilege', async function (assert) {
    assert.expect(1);
    stubCurrentUser({ privileges: [] });
    stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
    await render(hbs`<Admin::Roles />`);
    assert.equal(findAll('[data-test-id="agent-count"]').length, 0, 'Agent count should not be visible');
  });

  test('Show agent count if user has view_agents privilege', async function (assert) {
    assert.expect(1);
    stubCurrentUser({ privileges: ['manage_roles', 'view_agents'] });
    stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
    await render(hbs`<Admin::Roles />`);
    assert.equal(findAll('[data-test-id="agent-count"]').length, ROLE_FIXTURES.length, 'Agent count must be visible');
  });

  test('Load all admin roles when there are many agent roles', async function (assert) {
    // Test fix for #FS-195132
    const testAgentRoles = [];
    for(let i=0; i<51; i++) {
      testAgentRoles.push({
        "id": 76000110500 + i,
        "name": `Agent Role ${i+1}`,
        "created_at": "2024-05-29T13:17:58Z",
        "updated_at": "2024-05-29T13:17:58Z",
        "default": false,
        "role_type": 2,
        "privileges": [],
        "user_count": null,
        "description": ""
      });
    }
    let allRoles = [...this.server.db.roles, ...testAgentRoles];
    allRoles.sort((a,b) => a.name.localeCompare(b.name));
    this.server.db.roles.remove();
    this.server.db.roles.insert(allRoles);

    await render(hbs`<Admin::Roles />`);

    const adminRolesCount = this.server.db.roles.filter((role) => role.role_type === 1).length;
    assert.equal(findAll('.role.admin-role').length, adminRolesCount, 'All admin roles have been loaded');
  });
});
