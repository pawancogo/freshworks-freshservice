import { module, test } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import sinon from "sinon";
import { setupMirage } from "ember-cli-mirage/test-support";

import { set } from "@ember/object";
import { A } from "@ember/array";
import Service from "@ember/service";

import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import alertList from "freshservice/tests/pages/components/module-ams/alert-list";

class MockSocketsAlertAutoRefreshRtsService extends Service {
	createdAlerts = A([]);
	updatedAlerts = A([]);

	// temp boolean added just for the sake of tests
	resetAlertsWasCalled = false;

	initializeRTSConnection() {}
	closeRTSConnection() {}
	resetAlerts() {
		this.resetAlertsWasCalled = true;
	}
}

async function renderComponent() {
	await render(hbs`<ModuleAms::List::AutoRefresh
		@onAutoRefreshReload={{onAutoRefreshReload}}
	/>`);
}

module("Integration | Component | module-ams | list | auto-refresh", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser();
		stubCurrentAccount();
		this.owner.register("service:socket-actions-rts", Service.extend({}));
		this.owner.register(
			"service:sockets.alert-auto-refresh-rts",
			MockSocketsAlertAutoRefreshRtsService
		);
	});

	hooks.afterEach(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
		this.owner.destroy("service:socket-actions-rts");
		this.owner.destroy("service:sockets.alert-auto-refresh-rts");
	});

	// 1. Basic render - single notification
	test("it should render single notification", async function (assert) {
		// Arrange
		let stub = sinon.stub();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		let EXPECTED_TEXT = `1 ${this.intl.t('fs.ams.list.auto_refresh.created.singular')}`;

		this.set("onAutoRefreshReload", stub);
		set(service, "createdAlerts", A(["CPU 1"]));

		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertList.autoRefreshNotificationText.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			"Alert notification appears as expected (1 New alert)"
		);
	});

	// 2. Render multiple notification
	test("it should render multiple notifications", async function (assert) {
		// Arrange
		let stub = sinon.stub();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		let EXPECTED_TEXT = `3 ${this.intl.t('fs.ams.list.auto_refresh.created.plural')}`;

		set(this, "onAutoRefreshReload", stub);
		set(service, "createdAlerts", A(["CPU 1", "CPU 2", "CPU 3"]));

		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertList.autoRefreshNotificationText.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			"Alert notification appears as expected (3 New alerts)"
		);
	});

	// 3. Action check
	test("it should call handler on clicking on the notification", async function (assert) {
		// Arrange
		let spy = sinon.spy();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		this.set("onAutoRefreshReload", spy);
		set(service, "createdAlerts", A(["CPU 1"]));
	
		// Act
		await renderComponent();
		await alertList.clickAutoRefreshNotification();

		// Assert
		assert.ok(
			spy.calledOnce,
			"Notification click handler was called once as expected"
		);
		assert.ok(
			service.resetAlertsWasCalled,
			"'resetAlerts()' was called on 'SocketsAlertAutoRefreshRtsService' as expected"
		);
	});


	// 4. Basic render - single alert update notification
	test("it should render single alert update notification", async function (assert) {
		// Arrange
		let stub = sinon.stub();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");	
		let EXPECTED_TEXT = `1 ${this.intl.t('fs.ams.list.auto_refresh.updated.singular')}`;

		this.set("onAutoRefreshReload", stub);
		set(service, "updatedAlerts", A([11]));

		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertList.autoRefreshNotificationText.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			"Alert notification appears as expected (1 alert updated)"
		);
	});
	

	// 5. Render multiple alert updated notification
	test("it should render multiple alert updated notifications", async function (assert) {
		// Arrange
		let stub = sinon.stub();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		let EXPECTED_TEXT = `3 ${this.intl.t('fs.ams.list.auto_refresh.updated.plural')}`;

		set(this, "onAutoRefreshReload", stub);
		set(service, "updatedAlerts", A([11, 12, 13]));

		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertList.autoRefreshNotificationText.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			"Alert notification appears as expected (3 alerts updated)"
		);
	});

	// 6. Render multiple alert created and updated notification
	test("it should render multiple alert created and updated notifications", async function (assert) {
		// Arrange
		let stub = sinon.stub();
		let service = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		let EXPECTED_TEXT = `2 ${this.intl.t('fs.ams.list.auto_refresh.created.plural')} 3 ${this.intl.t('fs.ams.list.auto_refresh.updated.plural')}`;

		set(this, "onAutoRefreshReload", stub);
		set(service, "createdAlerts", A(["CPU 1", "CPU 2"]));
		set(service, "updatedAlerts", A([11, 12, 13]));

		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertList.autoRefreshNotificationText.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			"Alert notification appears as expected (2 new alerts 3 alerts updated)"
		);
	});

});
