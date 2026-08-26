import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | Fragment | status-page | status-group-settings', function (hooks) {
	setupTest(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createFragment('fragments/status-page/status-group-settings', {});
		assert.ok(model);
	});
});
