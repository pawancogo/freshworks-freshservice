import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | disruption-status', function (hooks) {
	setupTest(hooks);
	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.serializer = this.store.serializerFor('status-page/disruption-status');
	});

	test('it normalizes response and wraps array payload', function (assert) {
		let payload = [
			{ id: 1, name: 'Status 1' },
			{ id: 2, name: 'Status 2' },
		];

		let normalizedResponse = this.serializer.normalizeResponse(
			this.store,
			'disruption-status',
			payload,
			null,
			'findAll'
		);

		assert.strictEqual(
			normalizedResponse.included.length,
			2,
			'normalizeResponse returns expected response'
		);
	});

	test('it correctly maps payload key to model name', function (assert) {
		let modelName = this.serializer.modelNameFromPayloadKey(
			'status-page/disruption-statuses'
		);

		assert.strictEqual(
			modelName,
			'status-page/disruption-status',
			'modelNameFromPayloadKey returns correct model name'
		);
	});
});
