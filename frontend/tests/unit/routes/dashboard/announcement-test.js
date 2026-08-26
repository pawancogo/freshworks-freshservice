import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const MOCK_DATA = {
	announcementId: 1,
	defaultDashboardId: 1000004107,
}

module('Unit | Route | Dashboard/announcement', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		setProperties(this, {
			route: this.owner.lookup('route:dashboard/announcement'),
			store: this.owner.lookup('service:store'),
		})

		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('model hook: should return correct model data', async function (assert) {
		const defaultDashboard = await this.store.findRecord('dashboard', MOCK_DATA.defaultDashboardId);

		const model = await this.route.model({ id: MOCK_DATA.announcementId });
		assert.equal(model.dashboard.name, defaultDashboard.name, "Should match dashboard name");
		assert.equal(model.announcementId, MOCK_DATA.announcementId, "Should return correct announcement id");
	});

	test('model hook: should show error flash if api fails', async function (assert) {
		let errorFlash = spyFlashMessage('danger');
		this.server.get('/api/_/dashboards/:id', null, 500);

		await this.route.model({ id: MOCK_DATA.announcementId });

		assert.ok(errorFlash.calledOnce);
	});
});
