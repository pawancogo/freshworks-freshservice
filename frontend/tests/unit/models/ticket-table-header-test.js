import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | ticket table header', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('ticket-table-header', {});
		assert.ok(model);
	});
});
