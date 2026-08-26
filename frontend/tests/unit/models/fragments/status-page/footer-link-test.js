import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | Fragment | status-page | footer-link', function (hooks) {
	setupTest(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createFragment('fragments/status-page/footer-link', {});
		assert.ok(model);
	});
});
