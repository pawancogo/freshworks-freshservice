import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";


const STUB_TRANSITION = {
  abort: () => {/*Do Nothing*/}
}

const ADMIN_USER = {
	privileges: ["admin_tasks"]
};

module('Unit | Route | admin/freddy-features/index', function(hooks) {
  setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

  let sinon;

	hooks.beforeEach(function () {
    stubCurrentAccount({
      subscription: {
        subscription_plan: 'Pro'
      }
    });
		stubCurrentUser(ADMIN_USER);
    this.route = this.owner.lookup('route:admin/freddy-features/index');
    this.currentAccount = this.owner.lookup('service:current-account');
    this.currentUser = this.owner.lookup('service:current-user');
    this.route.set('transitionTo', () => {/*Do Nothing*/});
    sinon = getSinonContext();
  });

  test('it exists', function(assert) {
    assert.ok(this.route);
  });

  test('beforeModel hook: should allow users with privilege and account with respective features', async function(assert) {
    const abortSpy = sinon.stub(STUB_TRANSITION, 'abort');
    await this.route.beforeModel(STUB_TRANSITION);
    assert.ok(abortSpy.notCalled, 'Route not aborted');

    //should not allow users without admin privilege'
    this.currentUser.privileges = [];
    await this.route.beforeModel(STUB_TRANSITION);
    assert.ok(abortSpy.called, 'Route is aborted');

    abortSpy.reset();
    this.currentUser.privileges = [];
    this.currentAccount.set('temp_features', []);
    await this.route.beforeModel(STUB_TRANSITION);
    assert.ok(abortSpy.called, 'Route is aborted');
  });
});
