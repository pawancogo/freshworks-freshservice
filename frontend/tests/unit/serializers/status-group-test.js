import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | status group', function (hooks) {
	setupTest(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('status-group');

		assert.ok(serializer);
	});

	test('it serializes records', function (assert) {
		let store = this.owner.lookup('service:store');
		let record = store.createRecord('status-group', {});

		let serializedRecord = record.serialize();

		assert.ok(serializedRecord);
	});
});
