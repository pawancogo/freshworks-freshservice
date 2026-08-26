import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const TEST_ACCOUNT = {
  subscription: {
    account_in_trail: true
  },
  showRecommendedFeatures: false
};

module('Unit | Route | recommended', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:recommended');
    assert.ok(route);
  });

  test('Recommended page route transition gets aborted when conditions are not met', async function(assert) {
    const transitionToSpy = sinon.spy();
    let route = this.owner.lookup('route:recommended');
    stubCurrentAccount(TEST_ACCOUNT);

    // Assert
    let isAbortCalled = false;
    const transition = {
      abort: () => {
        isAbortCalled = true;
      }
    };
    sinon.stub(route, 'transitionTo').value(transitionToSpy);
    await route.beforeModel(transition);
    assert.true(isAbortCalled, 'Route aborted when required priveleges and features are not present');
  });
});