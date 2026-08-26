import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | journeys/requests/show', function(hooks) {
  setupTest(hooks);

  test('model hook returns the id from params', function(assert) {
    let route = this.owner.lookup('route:journeys/requests/show');

    let params = { id: 'abc123' };
    let result = route.model(params);

    assert.strictEqual(result.id, params.id, 'model hook returns the correct id');
  });
});