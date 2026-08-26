import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | migrate agent workspace mapping', function(hooks) {
  setupTest(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('migrate-agent-workspace-mapping');

    assert.ok(serializer);
  });
});
