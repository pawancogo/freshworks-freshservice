import { module, skip } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import EmberObject from "@ember/object";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import ALERT_RULES from "freshservice/mirage/fixtures/alert_rules";

import VIEW_ALERT_RULE from 'freshservice/tests/pages/components/admin/itom/alert-rules';

const TEST_ACCOUNT = {
	features: ["alert_management"],
	temp_features: ["feb_ams_enhancements"]
};

const TEST_ALERT_RULE = ALERT_RULES[0];

async function renderComponent() {
	await render(hbs`<Admin::Itom::AlertRule @model={{model}} />`);
}

module("Integration | Component | admin | alert-rule | view", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);

		const router = this.owner.lookup("router:main");
		router.setupRouter();
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
	});

	skip("it should display the alert rule name and description", async function (assert) {
		// Arrange
		this.set("model", EmberObject.create(TEST_ALERT_RULE));

		// Act
		await renderComponent();

		// Assert
		assert.equal(VIEW_ALERT_RULE.titleText, "DataDog Staging Rule", "Alert Rule Title rendered properly");
		assert.equal(VIEW_ALERT_RULE.descriptionText, "DataDog APM for Staging", "Alert Rule Description rendered properly");
	});

})
