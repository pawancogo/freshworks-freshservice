import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | sharepoint-connector', function (hooks) {
	setupTest(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('sharepoint-connector', {});
		assert.ok(model);
	});

	test('siteIds has default value', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('sharepoint-connector', {});
		assert.deepEqual(model.siteIds, [], 'The default value of siteIds should be an empty array');
  });
});
