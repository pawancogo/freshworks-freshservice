import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | user', function(hooks) {
  setupTest(hooks);

  test('isGuestUser returns true when userRole is 2', function(assert) {
    const store = this.owner.lookup('service:store');
    const user = store.createRecord('user', {
      userRole: 2
    });

    assert.true(user.isGuestUser, 'isGuestUser should be true when userRole is 2');

  });

  test('isGuestUser returns false when userRole is not 2', function(assert) {
    const store = this.owner.lookup('service:store');
    const user = store.createRecord('user', {
      userRole: 1
    });

    assert.false(user.isGuestUser, 'isGuestUser should be false when userRole is not 2');
  });
}); 