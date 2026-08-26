import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const STUB_ACCOUNT = {
	temp_features: ["alert_automator"]
};

const transition = {
  abort: () => {},
  to: {
    name: 'admin.itom.alert-rules.index'
  }
}

module('Unit | Route | admin/itom/alert-rules', function(hooks) {
  setupTest(hooks);
	setupSinonSandbox(hooks);

  let sinon;

  hooks.beforeEach(function () {
    stubCurrentAccount(STUB_ACCOUNT);
    this.route = this.owner.lookup('route:admin/itom/alert-rules');
		this.router = this.owner.lookup("router:main");
    this.currentAccount = this.owner.lookup('service:current-account');
    this.route.set('router', {
      transitionTo: () => {}
    });
    sinon = getSinonContext();
  });

  test('check route exists', function(assert) {
    let route = this.owner.lookup('route:admin/itom/alert-rules');
    assert.ok(route);
  });

  test('beforeModel hook: should allow the user who does not have alert automator temp feature', async function (assert) {
    this.currentAccount.temp_features = [];
		const abortSpy = sinon.stub(transition, 'abort');
    await this.route.beforeModel(transition);
    assert.ok(abortSpy.notCalled, 'Route is not aborted');
  });

  test('beforeModel hook: should not allow the user who have alert automator temp feature and redirect to alert grouping route', async function (assert) {
		const transitionToSpy = sinon.stub(this.route.router, 'transitionTo');
    await this.route.beforeModel(transition);
    assert.ok(transitionToSpy.calledWith('admin.itom.alert-grouping'));
  });
});
