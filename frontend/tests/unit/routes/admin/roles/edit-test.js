import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import ROLE_FIXTURES from 'freshservice/mirage/fixtures/roles';

module('Unit | Route | admin/roles/edit', function (hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount();
    setProperties(this, {
      route: this.owner.lookup('route:admin/roles/edit'),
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

  test('model hook: should return correct role record', async function (assert) {
    const params = { role_id: ROLE_FIXTURES[0].id };
    const role = await this.route.model(params);
    assert.equal(role.name, ROLE_FIXTURES[0].name, "Role name should match");
  });

  test('beforeModel hook: should allow the transition if user is authorised to edit the role', async function (assert) {
    const transitionObj = { abort: this.sinon.spy() }
    this.route.beforeModel(transitionObj);
    assert.notOk(transitionObj.abort.calledOnce, "Transition was not aborted");
  });
});
