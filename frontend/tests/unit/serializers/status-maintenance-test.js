import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | status maintenance', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function() {
    this.store = this.owner.lookup('service:store');
    this.serializer = this.store.serializerFor('status-maintenance');
  });

  test('it exists', function(assert) {
    assert.ok(this.serializer);
  });

  test('it serializes records', function(assert) {
    let record = this.store.createRecord('status-maintenance', {});
    let serializedRecord = record.serialize();
    assert.ok(serializedRecord);
  });

  test('extractId constructs composite key when both status_page_id and id are present', function(assert) {
    const resourceHash = { id: 7, status_page_id: 2 };
    const compositeId = this.serializer.extractId({}, resourceHash);
    assert.equal(compositeId, '2:7', 'Returns composite status_page_id:id when both fields are present');
  });
});
