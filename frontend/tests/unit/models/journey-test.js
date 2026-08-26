import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | journey', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
  });

  test('should generate the correct initiatorConfig default value', function (assert) {
    const model = this.store.createRecord('journey');

    assert.deepEqual(model.initiatorConfig, {}, '`initiatorConfig` defaults to an empty object');
  });
});
