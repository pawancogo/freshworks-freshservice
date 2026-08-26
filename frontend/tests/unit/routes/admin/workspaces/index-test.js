import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | admin/workspaces/index', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:admin/workspaces/index');
    assert.ok(route);
  });

  test('MSP_ENV: it redirects to clients.index', function(assert) {
    let route = this.owner.lookup('route:admin/workspaces/index');
    let transitionStub = {
      abort: () => assert.step('abort called')
    };

    route.transitionTo = (routeName) => {
      assert.step(`transitioned to ${routeName}`);
    };

    route.beforeModel(transitionStub);

    assert.verifySteps(['abort called', 'transitioned to clients.index']);
  });
});