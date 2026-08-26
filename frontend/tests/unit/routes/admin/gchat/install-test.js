import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

const MOCK_MODEL = {
	uninstall_in_progress: false,
	installed: false,
};

module('Unit | Route | admin/gchat/install', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.gchatController = this.owner.lookup('controller:admin/gchat');
		this.route = this.owner.lookup('route:admin/gchat/install');
		this.model = MOCK_MODEL;
	});

	test('it should return expected model', async function (assert) {
		this.gchatController.set('model', this.model);
		const modelData = await this.route.model();
		assert.deepEqual(modelData, MOCK_MODEL, 'should return expected model');
	});
});
