import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Unit | Route | clients/view/show', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks, {
    fs: {
      errors: {
        not_allowed: 'You are not allowed to access this page!'
      }
    }
  });

  hooks.beforeEach(async function () {
    this.router = this.owner.lookup('service:router');
    this.sinon = getSinonContext();
  });

  hooks.afterEach(function () {
    this.owner.destroy('route:clients/view/show');
    this.owner.destroy('service:router');
  });

  test('it exists', function (assert) {
    this.route = this.owner.lookup('route:clients/view/show');
    assert.ok(this.route);
  });

  test('should redirect to home page, if msp is not enabled', async function (assert) {
    assert.expect(3);
    stubCurrentAccount({ msp: false });
    let transition = {
      abort: this.sinon.spy(),
      targetName: 'clients.details',
    };

    this.route = this.owner.lookup('route:clients/view/show');
    this.sinon.stub(this.router, 'transitionTo');
    let flashMessageSpy = spyFlashMessage('danger');

    await this.route.beforeModel(transition);

    assert.ok(transition.abort.calledOnce, 'transition aborted');
    assert.ok(
      flashMessageSpy.calledWith(this.intl.t('fs.errors.not_allowed')),
      'flash message displayed'
    );
    assert.ok(
      this.router.transitionTo.calledWith('dashboard.index'),
      'redirected to dashboard.index'
    );
  });

  test('MSP_ENV: should not redirect to home page, if msp is enabled', async function (assert) {
    assert.expect(3);
    stubCurrentAccount({ msp: true });
    stubCurrentUser({
			privileges: ['view_workspace']
		});
    this.route = this.owner.lookup('route:clients/view/show');
    let transition = {
      abort: this.sinon.spy(),
      targetName: 'clients.details',
    };

    this.sinon.stub(this.router, 'transitionTo');
    this.route.clientsService = this.owner.lookup('service:clients');
    let flashMessageSpy = spyFlashMessage('danger');

    await this.route.beforeModel(transition);

    assert.ok(flashMessageSpy.notCalled, 'flash message not displayed');
    assert.ok(transition.abort.notCalled, 'transition not aborted');
    assert.ok(this.router.transitionTo.notCalled, 'transitionTo not called');
    this.privilege = 'view_tickets';
  });
});