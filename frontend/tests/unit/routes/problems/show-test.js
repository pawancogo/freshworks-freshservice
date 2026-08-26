import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | problems/show', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:problems/show');
    assert.ok(route);
  });
});
