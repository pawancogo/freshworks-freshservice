import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import Service from '@ember/service';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

module('Unit | Route | Dashboard/new', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		setProperties(this, {
			route: this.owner.lookup('route:dashboard/new'),
			sinon: getSinonContext(),
		})
		this.route.set('transitionTo', this.sinon.spy());
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('model hook: should return a default dashboard', async function (assert) {
		const dashboardRecord = await this.route.model();
		assert.ok(dashboardRecord.name, this.intl.t('fs.dashboard.team_dashboard.new.new_dashboard'), "Should set correct name for the dashboard");
		assert.ok(dashboardRecord.visibility, "3", "Should set correct visibility for new dashboard");
	});

	test('beforeModel hook: should not allow new dashboard transition', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		await this.route.beforeModel();
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.not_allowed')), "Flash message shown for unauthorised route access");
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard'), "Should transition to default dashboard");
	});

	test('willTransition event: should allow navigation if model is not dirty', async function (assert) {
		this.owner.register('service:page-nav-validation', Service.extend({ isModelDirty: false }));
		const isNavAllowed = await this.route.willTransition({});
		assert.ok(isNavAllowed);
		this.owner.destroy('service:page-nav-validation');
	});

	test('willTransition event: should abort transition if user cancel on confirmation', async function (assert) {
		this.owner.register('service:page-nav-validation', Service.extend({ isModelDirty: true }));
		this.sinon.stub(window, 'confirm').returns(false);

		const transition = { abort: this.sinon.spy() }
		await this.route.willTransition(transition);
		assert.ok(window.confirm.calledOnce, "Should ask for confirmation");
		assert.ok(transition.abort.calledOnce, "Abort spy was called once");

		window.confirm.restore();
		this.owner.destroy('service:page-nav-validation');
	});

	test('activate & deactivate event: should handle beforeunload event', async function (assert) {
		this.sinon.stub(this.route, 'beforeUnloadListener');

		this.route.activate();
		window.dispatchEvent(new Event("beforeunload"));
		assert.ok(this.route.beforeUnloadListener.calledOnce);

		this.route.deactivate();
		window.dispatchEvent(new Event("beforeunload"));
		assert.ok(this.route.beforeUnloadListener.calledOnce);

		this.route.beforeUnloadListener.restore();
	});

	test('beforeUnloadListener function: should prevent default event behaviour', async function (assert) {
		this.owner.register('service:page-nav-validation', Service.extend({ isModelDirty: true }));

		const event = { preventDefault: this.sinon.spy() }
		this.route.beforeUnloadListener(event);
		assert.ok(event.preventDefault.calledOnce);

		this.owner.destroy('service:page-nav-validation');
	});
});
