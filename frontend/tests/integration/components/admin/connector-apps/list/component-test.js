import { module, test } from 'qunit';
import { render } from "@ember/test-helpers";
import { setProperties } from '@ember/object';
import { setupRenderingTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from "ember-cli-htmlbars";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from "sinon";
import Service from '@ember/service';
import connectorApp from 'freshservice/tests/pages/components/admin/connector-apps/connector-apps';

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

class MockMarketplaceAdapterService extends Service {
	marketplaceManager;
	static self;

	constructor() {
		super(...arguments);
		this.marketplaceManager = {
			getCollections: this.getCollections
		}
	}

	initializeMarketplaceManager() {
		return {
			getApps: () => {}
		};
	}

	getCollections() {
		return {
			apps: self.server.db.marketplaceApps
		}
	}
}

class MockDevpsService extends Service {
	static self;
	constructor() {
			super(...arguments);
			this.devopsApps = [...self.server.db.marketplaceApps];
	}
}

module("Integration | Component | admin | connector-apps", function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			features: ['devops_platform']
		});
		setProperties(this, {
			router: this.owner.lookup('service:router')
		});
		this.owner.unregister('service:marketplaceAdapter');
		MockMarketplaceAdapterService.self = this;
		this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
	});

	test("should render all available apps items in the gallery list", async function (assert) {
		this.server.createList('marketplace-app', 10);
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.equal(connectorApp.availableAppsList, 10, "Available App list container is visible");
		await connectorApp.installAppBtn(); // clicking app on the first item in the gallery
		assert.ok(spy.calledOnceWith(this.server.db.marketplaceApps[0]), "Marketplace app select called");
		assert.ok(connectorApp.isAppModalVisible, 'Marketplace app sidemodel shown');
		assert.ok(connectorApp.isFreeTaskVisible, 'Free task is shown');
		assert.notOk(connectorApp.isPaidTaskVisible, 'Paid task not shown');
	});

	test("should render all installed apps items in the gallery list", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , () => { return null });
		sinon.stub(this.router, 'transitionTo');
		this.server.createList('marketplace-app', 10, {installed: true});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.equal(connectorApp.installedAppsList, 10, "Installed App list container is visible");
		await connectorApp.editSettings(); // clicking app on the first item in the gallery
		assert.ok(connectorApp.isAppModalVisible, 'Marketplace app sidemodel shown');
		await connectorApp.configureBtn(); // clicking app on the first item in the gallery
		assert.ok(spy.calledOnceWith(this.server.db.marketplaceApps[0]), "Marketplace app select called");
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(connectorApp.isFreeTaskVisible, 'Free task shown');
		assert.notOk(connectorApp.isPaidTaskVisible, 'Paid task not shown');
	});

	test("Should show task usage warning", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , () => { return {
			"task_count": 500,
			"task_limit": 500,
			"plan_id": 'freshworks_trial',
			"current_billing_period_end": "2024-01-01T00:10:31.265-08:00",
			"current_billing_period_start": "2023-12-01T00:10:31.265-08:00"
		}});
		this.server.createList('marketplace-app', 10, {installed: true});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.ok(connectorApp.isTaskWarningVisible);
	});

	test("Should show task usage error", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , () => { return {
			"task_count": 500,
			"task_limit": 500,
			"plan_id": 'freshworks_paid',
			"current_billing_period_end": "2024-01-01T00:10:31.265-08:00",
			"current_billing_period_start": "2023-12-01T00:10:31.265-08:00"
		}});
		this.server.createList('marketplace-app', 10, {installed: true});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.ok(connectorApp.isTaskErrorVisible);
	});

	test("Should show task usage info", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , () => { return {
			"task_count": 480,
			"task_limit": 500,
			"plan_id": 'freshworks_paid',
			"current_billing_period_end": "2024-01-01T00:10:31.265-08:00",
			"current_billing_period_start": "2023-12-01T00:10:31.265-08:00"
		}});
		this.server.createList('marketplace-app', 10, {installed: true});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.ok(connectorApp.isTaskInfoVisible);
	});

	test("Should show task usage info modal", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , () => { return {
			"task_count": 501,
			"task_limit": 500,
			"plan_id": 'freshworks_paid',
			"current_billing_period_end": "2024-01-01T00:10:31.265-08:00",
			"current_billing_period_start": "2023-12-01T00:10:31.265-08:00"
		}});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		this.server.createList('marketplace-app', 10, {installed: true});
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		await connectorApp.tasksInfoModalBtn(); // clicking app on task info modal trigger button
		assert.ok(connectorApp.isTasksInfoModalVisible, 'Tasks info modal shown');
	});

	test("should install a app in the gallery list", async function (assert) {
		this.server.createList('marketplace-app', 3);
		const onAppSelect = (selectedApp, onAppInstall) => { onAppInstall(); };
		this.set('onAppSelect', onAppSelect);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.equal(connectorApp.installedAppsList, 0, "0 Installed App list container is visible");
		assert.equal(connectorApp.availableAppsList, 3, "3 Available App list container is visible");
		await connectorApp.installAppBtn(); // clicking app on the first item in the gallery
		assert.equal(connectorApp.availableAppsList, 2, "2 Available App list container is visible");
		assert.equal(connectorApp.installedAppsList, 1, "1 Installed App list container is visible");
	});

	test("Show free task banner if task usage api throws error", async function (assert) {
		this.server.get('/api/_/workato/tenant/task-usage' , {}, 500);
		this.server.createList('marketplace-app', 10, {installed: true});
		const spy = sinon.spy();
		this.set('onAppSelect', spy);
		await render(hbs`<Admin::ConnectorApps @onAppSelect={{onAppSelect}}/>`);
		assert.ok(connectorApp.isFreeTaskVisible, 'Free task shown');
	})

	test('Should reroute to devops connection page when click on configure button in devops app', async function(assert) {
		MockDevpsService.self = this;
		this.owner.register('service:devops', MockDevpsService);
		// adding devops app name in marketplace response to pass the devops app name check in onConfigure method
		this.server.createList('marketplace-app', 1, { name:  'jira_connector_1', installed: true});
		sinon.stub(this.router, 'transitionTo');

		await render(hbs`<Admin::ConnectorApps />`);

		await connectorApp.configureBtn();
		assert.true(this.router.transitionTo.calledWithExactly('admin.devops_tools.show', 1));
	})
})
