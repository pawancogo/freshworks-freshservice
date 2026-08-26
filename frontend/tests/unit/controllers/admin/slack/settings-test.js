import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | admin/slack/settings', function(hooks) {
  setupTest(hooks);
  
  test('it should reset setup query param', function(assert) {
    let controller = this.owner.lookup('controller:admin/slack/settings');
    controller.set('setup', true);
    controller.resetSetupParams();
    assert.notOk(controller.setup, 'should reset setup query param');
  });
});
