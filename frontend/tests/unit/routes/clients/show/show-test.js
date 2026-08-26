import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';
import { setupMirage } from 'ember-cli-mirage/test-support';
import EmberObject from '@ember/object';

module('Unit | Route | clients/show', function (hooks) {
  setupTest(hooks);
	setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks, {
    fs: {
      errors: {
        not_allowed: 'You are not allowed to access this page!'
      }
    }
  });

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.router = this.owner.lookup('service:router');
    this.intl = this.owner.lookup('service:intl');
    this.sinon = getSinonContext();
  });

  hooks.afterEach(function () {
    this.owner.destroy('service:store');
    this.owner.destroy('route:clients/show');
    this.owner.destroy('service:current-account');
    this.owner.destroy('service:intl');
  });

  test('it exists', function (assert) {
    this.route = this.owner.lookup('route:clients/show');
    assert.ok(this.route);
  });

  test('should redirect to home page, if msp is not enabled', async function (assert) {
    assert.expect(3);
    stubCurrentUser({
			privileges: ['']
		});
    let transition = {
      abort: this.sinon.spy(),
      targetName: 'clients.details',
    };

    this.route = this.owner.lookup('route:clients/show');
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

  test('should return correct model', async function (assert) {
    assert.expect(1);
    stubCurrentUser({
			privileges: ['view_workspace']
		});
    this.route = this.owner.lookup('route:clients/show');
    this.sinon.stub(this.store, 'findRecord').resolves({ name: 'Test' });

    const model = await this.route.model({ client_id: 1 });

		assert.equal(model.name, "Test", "Expected model is returned");
  });

  test('model load failure redirects to default page and shows flash message', async function (assert) {
    assert.expect(2);
    stubCurrentUser({
			privileges: ['view_workspace']
		});
    this.route = this.owner.lookup('route:clients/show');
    this.sinon.stub(this.router, 'transitionTo');
    let flashMessageSpy = spyFlashMessage('danger');

    this.sinon.stub(this.store, 'findRecord').rejects(new Error('Load failed'));

    await this.route.model({ client_id: 1 });

    assert.ok(
      flashMessageSpy.calledWith(this.intl.t('fs.errors.generic_error')),
      'flash message displayed'
    );
    assert.ok(
      this.router.transitionTo.calledWith(
        MODULE_CONFIG.viewRoute,
        MODULE_CONFIG.defaultView
      ),
      'redirected to default view'
    );
  });

  test('should reset query params and data on exit',async function (assert) {
    this.route = this.owner.lookup('route:clients/show');
    let controller = EmberObject.create({
      selected_item: '1',
      order_by: 'name',
      order_type: 'asc',
      per_page: 10,
      page: 1,
      state: 'all',
      current_tab: 'contacts',
    });
    await this.route.resetController(controller, false);
    assert.equal(controller.current_tab, 'contacts', 'current_tab should not be changed');
    await this.route.resetController(controller, true);
    assert.equal(controller.current_tab, null, 'current_tab reset to null');
    assert.equal(controller.selected_item, null, 'selected_item reset to null');
    assert.equal(controller.per_page, null, 'per_page reset to null');
    assert.equal(controller.page, null, 'page reset to null');
    assert.equal(controller.order_by, null, 'order_by reset to null');
    assert.equal(controller.order_type, null, 'order_type reset to null');
    assert.equal(controller.state, null, 'state reset to null');
  });
});
