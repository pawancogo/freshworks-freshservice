import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Route | Journeys | Requests | View | Show', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:journeys/requests/view/show');
    assert.ok(route);
  });
});
