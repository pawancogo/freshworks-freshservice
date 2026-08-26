import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | Fragment | status-page | settings', function (hooks) {
	setupTest(hooks);

	test('it exists and applies default boolean values', function (assert) {
		const store = this.owner.lookup('service:store');
		const model = store.createFragment('fragments/status-page/settings', {});

		assert.ok(model);
		assert.false(model.show_title);
		assert.false(model.restrict_to_internal_users);
	});
});
