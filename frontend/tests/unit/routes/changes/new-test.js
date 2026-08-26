import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | changes/new', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:changes/new');
    assert.ok(route);
  });
});
