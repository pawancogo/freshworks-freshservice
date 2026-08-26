import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';


module('Unit | Controller | workload', function (hooks) {
  setupTest(hooks);
  hooks.beforeEach(function () {
    this.controller = this.owner.lookup('controller:workload/index');
  })

  test('controller exists', function (assert) {
    assert.ok(this.controller);
  });
  test('controller has queryParams', function (assert) {
    assert.equal(('queryParams' in this.controller && this.controller.queryParams.length === 8), true, 'Query Params exist');
  });

  test('trigger controller reset action', function (assert) {
    let transitionRoute = '';
    const router = {
      transitionTo: function (route) {
        transitionRoute = route;
      }
    }
    this.controller.set('router', router);
    this.controller.send('resetFilter');
    assert.equal(transitionRoute, 'workload.index', 'Transition to workload index route');
  })
});
