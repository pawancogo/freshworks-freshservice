import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | admin/msteams/settings', function(hooks) {
  setupTest(hooks);
  
  test('it should reset setup query param', function(assert) {
    let controller = this.owner.lookup('controller:admin/msteams/settings');
		controller.set('setup', true);
		controller.resetSetupParams();
    assert.notOk(controller.setup, 'should reset setup query param');
  });
});
