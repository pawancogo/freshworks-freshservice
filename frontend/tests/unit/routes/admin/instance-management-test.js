import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";

const TEST_ACCOUNT = {
  temp_features: ['instance_management'],
};

module('Unit | Route | admin/instance-management/index', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount(TEST_ACCOUNT);
    setProperties(this, {
      route: this.owner.lookup('route:admin/instance-management'),
      sinon: getSinonContext(),
      currentAccount: this.owner.lookup('service:current-account')
    })
  });

  hooks.afterEach(function () {
    this.owner.destroy('service:currentAccount');
  });

  test('Check for Route Existence', function (assert) {
    assert.ok(this.route, "The route should exist.");
  });

  test('beforeModel hook: should abort the transition if user is not authorised to access this route', async function (assert) {
    this.currentAccount.temp_features = [];
    const transitionObj = { abort: this.sinon.spy() }
    await this.route.beforeModel(transitionObj);
    assert.ok(transitionObj.abort.calledOnce, "Transition was aborted");
  });
});
