import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";
import ROLE_FIXTURES from 'freshservice/mirage/fixtures/roles';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

module('Unit | Route | admin/roles/clone', function (hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount();
    setProperties(this, {
      route: this.owner.lookup('route:admin/roles/clone'),
      sinon: getSinonContext(),
      currentAccount: this.owner.lookup('service:current-account')
    });

    this.server.loadFixtures('roles');
  });

  hooks.afterEach(function () {
    this.owner.destroy('service:currentAccount');
  });

  test('Check for Route Existence', function (assert) {
		assert.ok(this.route, "The route should exist.");
  });

  test('model hook: Should copy and return the role record', async function (assert) {
    const params = { role_id: ROLE_FIXTURES[0].id };
    const role = await this.route.model(params);
    assert.equal(role.name, `${this.intl.t('fs.common.copy_of')} ${ROLE_FIXTURES[0].name}`, "Role name should match");
  });

  test('model hook: Should show error flash if error occurs while copying record', async function (assert) {
    this.server.get('/api/_/roles/:id', {}, 500);
    let routerService = this.owner.lookup('service:router');
    const transitionToStub = this.sinon.stub(routerService, 'transitionTo');
    const errorFlash = spyFlashMessage('danger');
    await this.route.model({ role_id: 'dummy' });
    assert.ok(errorFlash.calledOnce, "Error flash was called once");
    assert.ok(transitionToStub.calledOnceWithExactly('admin.roles.index'), 'Route was redirected to the roles index page')
  });

});
