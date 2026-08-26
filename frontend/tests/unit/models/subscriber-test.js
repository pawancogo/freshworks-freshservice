import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | Subscriber', function (hooks) {
	setupTest(hooks);

	test('should exists subscriber record', function(assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('subscriber', {});
		assert.ok(model);
	});
});
