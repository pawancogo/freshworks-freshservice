import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import Service from '@ember/service';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const MOCK_DATA = {
	defaultDashboardId: "1000004107",
	nonDefaultDashboardId: "1000008006"
}

module('Unit | Route | Dashboard/edit', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		setProperties(this, {
			route: this.owner.lookup('route:dashboard/edit'),
			sinon: getSinonContext(),
		})
		this.route.set('transitionTo', this.sinon.spy());

		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('model hook: should return correct dashboard record', async function (assert) {
		const dashboardRecord = await this.route.model({ dashboard_id: MOCK_DATA.defaultDashboardId });
		assert.ok(dashboardRecord.name, this.intl.t('fs.dashboard.team_dashboard.new.new_dashboard'), "Should return correct dashboard record");
	});

	test('model hook: should throw error if user has not edit access', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');

		await this.route.model({ dashboard_id: MOCK_DATA.nonDefaultDashboardId });
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.generic_error')), "Flash message shown for unauthorised edit access");
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.index'), "User was redirected to dashboard index page");
	});

	test('model hook: should throw error dashboard api fails', async function (assert) {
		this.server.get('/api/_/dashboards/:id', null, 500);
		const dangerFlash = spyFlashMessage('danger');

		await this.route.model({ dashboard_id: MOCK_DATA.nonDefaultDashboardId });
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), "Flash error message was shown");
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.index'), "User was redirected to dashboard index page");
	});

	test('afterModel hook: should call startPollingWidgetData function', async function (assert) {
		this.sinon.stub(this.route, 'startPollingWidgetData');

		await this.route.afterModel();
		assert.ok(this.route.startPollingWidgetData.calledOnce);

		this.route.startPollingWidgetData.restore();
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
		this.route.setupController();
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
