import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";

module('Unit | Route | admin/roles/index', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount();
    setProperties(this, {
      route: this.owner.lookup('route:admin/roles/index'),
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

  test('beforeModel hook: should allow the transition if user is authorised to access this route', async function (assert) {
    const transitionObj = { abort: this.sinon.spy() }
    this.route.beforeModel(transitionObj);
    assert.notOk(transitionObj.abort.calledOnce, "Transition was not aborted");
  });
});
