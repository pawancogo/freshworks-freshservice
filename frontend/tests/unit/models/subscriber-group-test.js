import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | subscriber-group', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		const store = this.owner.lookup('service:store');
		const model = store.createRecord('subscriber-group', {});

		assert.ok(model);
	});

	test('serviceIds defaults to an empty array', function (assert) {
		const store = this.owner.lookup('service:store');
		const model = store.createRecord('subscriber-group', {});

		assert.deepEqual(model.serviceIds, [], 'serviceIds defaultValue is an empty array');
	});

	test('verificationRequired defaults to true', function (assert) {
		const store = this.owner.lookup('service:store');
		const model = store.createRecord('subscriber-group', {});

		assert.true(model.verificationRequired, 'verificationRequired defaults to true');
	});
});
