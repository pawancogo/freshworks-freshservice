import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | currency-format', function(hooks) {
	setupTest(hooks);

	test('it exists', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('currency-format');

		assert.ok(serializer);
	});

	test('it has the correct primaryKey', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('currency-format');

		assert.equal(serializer.primaryKey, 'country_name', 'primaryKey is set to country_name');
	});

	test('it serializes records', function(assert) {
		let store = this.owner.lookup('service:store');
		let record = store.createRecord('currency-format', {});

		let serializedRecord = record.serialize();

		assert.ok(serializedRecord);
	});
});
