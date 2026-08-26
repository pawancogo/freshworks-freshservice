import { module, test } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import EmberObject from "@ember/object";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setProperties } from '@ember/object';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

import ALERT_RULES from "freshservice/mirage/fixtures/alert_rules";
import VIEW_ALERT_RULE from 'freshservice/tests/pages/components/admin/itom/alert-rules';

const TEST_ACCOUNT = {
	custom_translations: { "module_names": { "department": "department",}},
	features: ["alert_management"]
};

const TEST_MSP_ACCOUNT = {
	custom_translations: { "module_names": { "department": "department",}},
	features: ["alert_management", "msp_plugin"]
};

const TEST_USER = {
  language: "en"
}

const TEST_ALERT_RULE = ALERT_RULES[0];
const TEST_ALERT_RULE_1 = ALERT_RULES[2];

async function renderComponent() {
	await render(hbs`<Admin::Itom::AlertActions::Incidents
	@model     			= {{this.model}}
	@onUpdateModel 	= {{fn this.onUpdateModel}} />`);
}

module("Integration | Component | admin | alert-rule | view | alert-action | incidents", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	TEST_ALERT_RULE
	hooks.beforeEach(function () {
    stubCurrentUser(TEST_USER);
	});

	hooks.after(function () {
		this.owner.destroy("service:currentAccount");
	});

	test("it should display the alert rule action incident all fields add action disabled", async function (assert) {
		// Arrange
    stubCurrentAccount(TEST_ACCOUNT);

		setProperties(this, {
			model: EmberObject.create(TEST_ALERT_RULE),
			onUpdateModel: () => {}
		});

		// Act
		await renderComponent();

		// Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionIncidentAddActionIsDisabled, true, "Alert Rule Action Incident all fields present then add action diabled.");
	});


	test("it should display the alert rule action alert remove field row", async function (assert) {
		//Arrange
		stubCurrentAccount(TEST_ACCOUNT);
		setProperties(this, {
			model: EmberObject.create(TEST_ALERT_RULE_1),
			onUpdateModel: () => {}
		});

		await renderComponent();
		await VIEW_ALERT_RULE.actionIncidentNoteRemoveRow();
		await VIEW_ALERT_RULE.actionIncidentSearchInputFocus();
		//Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionIncidentKeyDDChoicesIsOpened, true, "Alert Rule Action Incident empty field dropdown opened.");

	});


	test("it should display the alert rule action alert add new field row", async function (assert) {
		//Arrange
		stubCurrentAccount(TEST_ACCOUNT);
		setProperties(this, {
			model: EmberObject.create(TEST_ALERT_RULE_1),
			onUpdateModel: () => {}
		});

		await renderComponent();
		await VIEW_ALERT_RULE.actionIncidentAddAction();

		//Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionIncidentKeyDDChoicesIsOpened, true, "Alert Rule Action Incident empty field dropdown opened.");

	});

	test("it should display the alert rule action alert add new field row and select a choice", async function (assert) {
		//Arrange
		stubCurrentAccount(TEST_MSP_ACCOUNT);
		setProperties(this, {
			model: EmberObject.create(TEST_ALERT_RULE_1),
			onUpdateModel: () => {}
		});

		await renderComponent();
		await VIEW_ALERT_RULE.actionIncidentAddAction();

		//Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionIncidentKeyDDChoicesIsOpened, true, "Alert Rule Action Incident empty field dropdown opened.");

		await VIEW_ALERT_RULE.actionIncidentKeyDDSelectFirstChoice();

		assert.equal(VIEW_ALERT_RULE.actionIncidentKeyDDChoicesIsOpened, false, "Alert Rule Action Incident empty field dropdown closed on choosing choice.");
	});
})
