import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | portal-customise/designer', function(hooks) {
  setupTest(hooks);

  test('it defines tryingOut as query param with null default', function(assert) {
    let controller = this.owner.lookup('controller:portal-customise/designer');

    assert.deepEqual(controller.queryParams, ['tryingOut']);
    assert.strictEqual(controller.tryingOut, null);
  });
});
