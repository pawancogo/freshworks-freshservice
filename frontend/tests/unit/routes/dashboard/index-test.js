import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { loc } from '@ember/string';

const MOCK_DATA = {
	dashboardId: '20',
}

module('Unit | Route | Dashboard', function (hooks) {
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
			route: this.owner.lookup('route:dashboard/index'),
			sinon: getSinonContext(),
		})
		this.route.set('transitionTo', this.sinon.spy());

		this.legacyStoreKey = loc('dashboard_key_%@_%@', [this.currentAccount.id, this.currentUser.userId]);
		this.lastVisitedKey = loc('%@_%@_lastVisited', [this.currentAccount.id, this.currentUser.userId]);
		localStorage.clear();
	});

	hooks.afterEach(function () {
		localStorage.clear();
		resetStorages();
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('beforeModel hook: should transition to legacy store dashboard', async function (assert) {
		localStorage.setItem(this.legacyStoreKey, MOCK_DATA.dashboardId);
		await this.route.beforeModel();
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.show', MOCK_DATA.dashboardId));
	});

	test('beforeModel hook: should transition to last visited dashboard', async function (assert) {
		localStorage.setItem(`storage:dashboard`, JSON.stringify({ [this.lastVisitedKey]: MOCK_DATA.dashboardId }));
		await this.route.beforeModel();
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.show', MOCK_DATA.dashboardId));
	});

	test('beforeModel hook: should transition to default dashboard', async function (assert) {
		await this.route.beforeModel();
		assert.ok(this.route.transitionTo.calledOnceWithExactly('dashboard.show', 'default'));
	});
});
