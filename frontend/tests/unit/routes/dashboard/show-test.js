import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { loc } from '@ember/string';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import resetStorages from 'ember-local-storage/test-support/reset-storage';

const MOCK_DATA = {
	dashboardId: "1000004107",
}

module('Unit | Route | Dashboard/show', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount();
		stubCurrentUser();

		setProperties(this, {
			currentAccount: this.owner.lookup('service:current-account'),
			currentUser: this.owner.lookup('service:current-user'),
			route: this.owner.lookup('route:dashboard/show'),
			store: this.owner.lookup('service:store'),
			sinon: getSinonContext(),
		})
		this.route.set('transitionTo', this.sinon.spy());

		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
		localStorage.clear();
	});

	hooks.afterEach(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
		localStorage.clear();
		resetStorages();
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('beforeModel hook: should abort the transition if user is not authorised to access a dashboard', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		const transitionObj = {
			to: {
				params: {
					dashboard_id: MOCK_DATA.dashboardId,
				}
			},
			abort: this.sinon.spy(),
		}
		this.route.beforeModel(transitionObj);
		assert.ok(transitionObj.abort.calledOnce, "Transition was aborted");
		assert.ok(errorFlash.calledOnce, "Error flash was shown");
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.show', 'default'), "User was redirected to default dashboard");
	});

	test('model hook: should return current dashboard record', async function (assert) {
		const dashboard = await this.store.findRecord('dashboard', MOCK_DATA.dashboardId);

		const model = await this.route.model({ dashboard_id: MOCK_DATA.dashboardId });
		assert.equal(model.name, dashboard.name, "Correct dashboard record was returned");
	});

	test('model hook: should show error flash on api error', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.get('/api/_/dashboards/:id', null, 500);

		await this.route.model({ dashboard_id: MOCK_DATA.dashboardId });
		assert.ok(errorFlash.calledOnce, "Error flash was shown");
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.show', 'default'), "User was redirected to default dashboard");
	});

	test('afterModel hook: should set current dashboard id as lastVisitedKey to localStore', async function (assert) {
		await this.route.afterModel({ isShared: true, id: MOCK_DATA.dashboardId });
		const lastVisitedKey = loc('%@_%@_lastVisited', [this.currentAccount.id, this.currentUser.userId]);
		assert.equal(
			JSON.parse(localStorage.getItem('storage:dashboard'))[lastVisitedKey],
			MOCK_DATA.dashboardId
		);
	});
});
