import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

const MOCK_MODEL = {
	uninstall_in_progress: true
};
module('Unit | Route | admin/msteams/install', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(function(){
		this.msteamsController = this.owner.lookup('controller:admin/msteams');
		this.route = this.owner.lookup('route:admin/msteams/install');
		this.model = MOCK_MODEL;
	});

  test('it should return expected model', async function(assert) {
		this.msteamsController.set('model', this.model);
		const modelData = await this.route.model();
    assert.deepEqual(modelData, MOCK_MODEL, 'should return expected model');
  });
});
