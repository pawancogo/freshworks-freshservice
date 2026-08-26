import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';

module('unit | route | admin/gchat/settings', function (hooks) {
	setupTest(hooks);

	const mockData = {
		uninstall_in_progress: false,
	};

	test('model hook returns the model from admin.gchat controller', function (assert) {
		assert.expect(2);
		let route = this.owner.lookup('route:admin/gchat/settings');

		route.controllerFor = function (name) {
			assert.strictEqual(name, 'admin.gchat', 'resolves parent gchat controller');
			return EmberObject.create({ model: mockData });
		};

		let model = route.model();
		assert.deepEqual(model, mockData, 'model hook returns parent controller model');
	});

	test('setup query param uses replace: true', function (assert) {
		let route = this.owner.lookup('route:admin/gchat/settings');
		assert.true(route.queryParams.setup.replace);
	});
});
