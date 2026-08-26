import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | journeys/activities', function (hooks) {
  setupTest(hooks);

  test('it exists', function (assert) {
    const route = this.owner.lookup('route:journeys/activities');
    assert.ok(route);
  });
});
