import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | status page', function (hooks) {
	setupTest(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let adapter = this.owner.lookup('adapter:status-page');
		assert.ok(adapter);
	});
});
