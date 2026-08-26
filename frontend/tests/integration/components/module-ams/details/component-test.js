import { test, module } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { setProperties } from "@ember/object";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import alertDetails from "freshservice/tests/pages/components/module-ams/alert-details";
import associateTicketActions from 'freshservice/tests/pages/components/module-ams/associate-ticket-actions';

import { ALERT_STATES } from 'freshservice/constants/ams/common';

const TEST_USER = {
	privileges: ["manage_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"],
	temp_features: ["ams_email_enhancements"]
};

async function renderComponent() {
	await render(hbs`<ModuleAms::Details
		@alert={{this.model}}
	/>`);
}

module("Integration | Component | module-ams | details", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');

		this.server.loadFixtures('users');
		this.server.loadFixtures('agents_groups');
		const agentsGroups = this.owner.lookup('service:agents-groups');
		await agentsGroups.taskInstance;
		const record = this.server.create("alert", 'withIncident', { archived: false });
		const TEST_ALERT = await this.store.findRecord('alert', record.id);
		setProperties(this, {
			model: TEST_ALERT,
			showSidebar: true
		})

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(function () {
		this.owner.unregister("service:store");
		this.owner.unregister("service:agents-groups");
		this.owner.unregister("service:current-user");
		this.owner.unregister("service:current-account");
	});

	test("it should render page elements and check for basic elements", async function (assert) {
		// Act
		await renderComponent();

		// Assert
		assert.equal(
			alertDetails.breadcrumbTitle,
			"#Alert-1",
			"Breadcrumb has '#Alert-1' as expected"
		);
		assert.equal(alertDetails.subjectContent, this.model.subject, "Subject is present as expected");
		assert.ok(alertDetails.isDateTimeDetailsVisible, "Date time details are present as expected");
		assert.ok(alertDetails.isDescriptionVisible, "Description is present as expected");
		assert.ok(alertDetails.isAlertPropertiesVisible, "Alert properties side pane is present as expected");
		assert.equal(alertDetails.tabs.length, 4, "Four tabs are present as expected");
		await alertDetails.clickLogsTab();
		assert.ok(alertDetails.isAlertLogsTabActive, "Alert logs tab is active as expected");
		assert.ok(alertDetails.isAlertLogsTableVisible, "Alert logs table is present as expected");
		assert.ok(alertDetails.isAlertLogsTabActive, "Alert logs tab is active as expected");
	});

	test("it should enable the 'Associate Incident' button when the alert is not associated with an incident", async function (assert) {
		// Arrange
		const	alert = this.server.create("alert");
		const storeRecord = await this.store.findRecord('alert', alert.id);
		this.set("model", storeRecord);

		// Act
		await renderComponent();

		await alertDetails.formUtils.selectBasicDropdown('drop-down-btn-more-dots');

		// Assert
		assert.notOk(
			associateTicketActions.associateButton.isDisabled,
			"'Associate Incident' button is enabled"
		);
	});

	test("it should not display 'Associate Incident' button without 'manage_alerts' privilege", async function (assert) {
		// Arrange
		stubCurrentUser(); // no 'manage_alerts' priv

		// Act
		await renderComponent();

		// Assert
		assert.notOk(
			alertDetails.moreActions.isPresent,
			"'Associate Incident' button is hidden"
		);
	});

	test("it should toggle properties sidepane when toggle button is clicked", async function (assert) {
		// Act
		await renderComponent();

		// Assert
		assert.ok(alertDetails.isToggleButtonActive,
			"Before toggle: Sidepane toggle button is active");
		assert.ok(alertDetails.isAlertPropertiesVisible,
			"Before toggle: Properties sidepane is visible");
		assert.notOk(alertDetails.isSeverityBadgeVisible,
			"Before toggle: Severity badge is not visible in title bar");

		// Act
		await alertDetails.togglePropertiesSidepane();

		// Assert
		assert.notOk(alertDetails.isToggleButtonActive, "After toggle: Side pane toggle button is not active");
		assert.ok(alertDetails.isSeverityBadgeVisible, "After toggle: Severity badge is visible in title bar");

	});

	test("it should check for basic elements in side pane", async function (assert) {
		// Act
		await renderComponent();

		// Assert
		assert.ok(alertDetails.isToggleButtonActive, "Toggle button is active as expected");
		assert.ok(alertDetails.isAlertPropertiesVisible, "Sidepane is visible as expected");
		assert.equal(alertDetails.alertPropertiesTitleText, this.intl.t("fs.ams.details.alert_properties"),
			"Title is present as expected");
		assert.equal(alertDetails.alertPropertiesSeverityText, this.model.severity,
			"Severity is present as expected");
		assert.equal(
			alertDetails.formUtils.getBasicDropdownSelectedText("status-dropdown"),
			this.intl.t(ALERT_STATES[this.model.state]),
			"State is present as expected"
		);
		assert.equal(alertDetails.alertPropertiesIntegrationNameText, this.model.integrationName,
			"Integration name is present as expected");
		assert.equal(alertDetails.alertPropertiesSourceNameText, this.model.sourceName,
			"Source name is present as expected");
		assert.equal(alertDetails.alertPropertiesNodeNameText, this.model.node,
			"Node name is present as expected");
		assert.equal(alertDetails.alertPropertiesResourceNameText, this.model.resource,
			"Resource name is present as expected");
		assert.equal(alertDetails.alertPropertiesMetricNameText, this.model.metricName,
			"Metric name is present as expected");
		assert.equal(alertDetails.alertPropertiesTagsText, this.model.tags.join(' '),
			"Tags is present as expected");
	});

	test("resolving the current alert via side pane dropdown works", async function (assert) {
		const successFlashSpy = spyFlashMessage();
		// Act
		await renderComponent();
		this.server.alert_resolved = true;
		await alertDetails.formUtils.selectBasicDropdown("status-dropdown", "fs.common.resolved");
		// Assert
		assert.ok(await successFlashSpy.calledWithExactly(this.intl.t('fs.ams.bulk_actions.success.resolve_alert_detail')),'Alert is resolved successfully');
	});

	test("acknowledging the alert works", async function (assert) {
		//Arrange
		await renderComponent();
		assert.equal(alertDetails.acknowledgeBtn.text, this.intl.t("fs.ams.details.acknowledge"), "Alert is yet to be acknowledge")
		await alertDetails.acknowledgeBtn.click();
		assert.ok(alertDetails.acknowledgeBtn.isDisabled, "Alert is acknowledged successfully")
	});

	test("check whether logs table is rendered properly or not for email integration", async function (assert) {
		const record = this.server.create('alert','withAcknowledgedBy', { sourceName: 'Email' });
		const TEST_ALERT = await this.store.findRecord('alert', record.id);

		setProperties(this, {
			model: TEST_ALERT,
			showSidebar: true
		})
		// Act
		await renderComponent();

		assert.equal(alertDetails.alertLogsTableColumns.length, 6, "Rendered 6 columns properly")
	});


	test("it should show archived badge if alert is archived", async function (assert) {
		// Arrange
		const alert = this.server.create("alert", { archived: true });
		const storeRecord = await this.store.findRecord('alert', alert.id);
		this.set("model", storeRecord);

		// Act
		await renderComponent();

		// Assert
		assert.equal(alertDetails.archivedBadgeContent, this.intl.t('fs.common.archived'), "Archived Tag has been rendered properly");
		assert.ok(alertDetails.unarchiveAlertBtn.isPresent,"Un archive button is present for archived alert");
		assert.notOk(alertDetails.acknowledgeAlertBtn.isPresent,"Acknowledge button is not rendered for archived alert");
		});

	test('it should remove archived badge if alert is unarchived', async function (assert) {
		const alert = this.server.create("alert", { archived: true });
		const storeRecord = await this.store.findRecord('alert', alert.id);
		this.set("model", storeRecord);

		// Act
		await renderComponent();

		await alertDetails.unarchiveAlertBtn.click();

		assert.ok(alertDetails.unarchivalModalContainer.isPresent,'alert unarchival confirmation modal is present');

		await alertDetails.restoreAlertBtn.click();

		assert.notOk(alertDetails.unarchivalModalContainer.isPresent,'alert unarchival confirmation modal is closed');
		assert.notOk(alertDetails.archivalBadge.isPresent,'alert archived badge is removed as expected');
	});

	test('render notes tab successfully',async function(assert){
		await renderComponent();

		await alertDetails.tabNotes.click();

		assert.ok(alertDetails.tabNotes.isActive,"Notes tab has rendered properly");
	})

});
