import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | offboarding request', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
  });

  test('should create a new record with appropriate showPageUrl when parent ticket is available', function(assert) {
    assert.expect(2);

    const offboardingReq = {
      'id': 11,
      'display_id': 11,
      'status': 3,
      'parentTicket': {
          'display_id': 54,
      }
    };

    let model = this.store.createRecord('offboarding-request', offboardingReq);
    assert.ok(model);
		assert.equal(model.showPageUrl, 'a/tickets/54');
  });

  test('should create a new record with appropriate showPageUrl when parent ticket is not available', function(assert) {
    assert.expect(2);

    const offboardingReq = {
      'id': 11,
      'display_id': 11,
      'status': 3,
    };

    let model = this.store.createRecord('offboarding-request', offboardingReq);
    assert.ok(model);
    assert.equal(model.showPageUrl, '/support/employee_offboarding/11');
  });
});
