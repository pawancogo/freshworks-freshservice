import BrActionState from 'freshservice/utils/br-action-state-util';
import { module, test } from 'qunit';

module('Unit | Utility | br-action-state', function () {
  test('default values are set correctly', function (assert) {
    assert.expect(2);
    const state = new BrActionState();
    assert.strictEqual(state.hidden, null);
    assert.true(state.editable);
  });
});