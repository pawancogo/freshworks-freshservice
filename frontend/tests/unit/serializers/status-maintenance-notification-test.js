import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | status maintenance notification', function (hooks) {
	setupTest(hooks);

	test('it normalize records', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('status-maintenance-notification');
		const notificationHash = {
			trigger: 'BEFORE_START',
		};
		let json = serializer.normalize(
			store.modelFor('status-maintenance-notification'),
			notificationHash
		);
		assert.strictEqual(json.data.attributes.trigger, 2);
	});
});
