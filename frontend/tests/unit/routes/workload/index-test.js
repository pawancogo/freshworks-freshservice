import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const NO_WORKLOAD_USER = {
	hasActiveFreshId: true,
	isAssumedUser: false
};

module('Unit | Route | workload/index', function (hooks) {
  setupTest(hooks);
  hooks.beforeEach(function () {
    this.route = this.owner.lookup('route:workload/index');
    this.route.set('currentAccount', this.owner.lookup('service:current-account'));
  });

  test('check route exists', function (assert) {
    assert.ok(this.route);
  });

  test('check before Model abort scenario', async function (assert) {

    let isAbortCalled = false;
    const transition = {
      abort: () => {
        isAbortCalled = true;
      }
    };
    await this.route.beforeModel(transition);
    assert.equal(isAbortCalled, true, 'Route aborted when workload feature not enabled');
  });

  test('check before Model abort scenario without workload privilege', async function (assert) {
    stubCurrentUser(NO_WORKLOAD_USER);
    let isAbortCalled = false;
    const transition = {
      abort: () => {
        isAbortCalled = true;
      }
    };
    await this.route.beforeModel(transition);
    assert.equal(isAbortCalled, true, 'Route aborted when if no privilege for workload');
  });
});
