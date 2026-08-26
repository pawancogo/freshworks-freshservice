import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Transform | hours', function(hooks) {
  setupTest(hooks);

	test('it deserializes hours correctly', function(assert) {
    const transform = this.owner.lookup('transform:hours');

    assert.strictEqual(transform.deserialize('10:30'), '10:30', 'Deserializes HH:MM correctly');
    assert.strictEqual(transform.deserialize('10.5'), '10.5', 'Deserializes decimal hours correctly');
  });

  test('it serializes hours correctly', function(assert) {
    const transform = this.owner.lookup('transform:hours');

    assert.strictEqual(transform.serialize('10:30'), '10:30', 'Serializes HH:MM correctly');
    assert.strictEqual(transform.serialize('10.5'), '10:30', 'Serializes decimal hours correctly');
  });
});
