import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | Journeys | Requests | View | Show', function(hooks) {

  setupTest(hooks);

  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:journeys/requests/view/show');
    assert.ok(controller);
  });

});
