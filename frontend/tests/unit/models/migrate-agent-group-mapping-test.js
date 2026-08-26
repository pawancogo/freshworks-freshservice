import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | migrate agent group mapping', function(hooks) {
  setupTest(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('migrate-agent-group-mapping', {});
    assert.ok(model);
  });
});
