import { module, test } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setProperties } from '@ember/object';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import VIEW_ALERT_RULE from 'freshservice/tests/pages/components/admin/itom/alert-rules';

const TEST_ACCOUNT = {
	custom_translations: { "module_names": { "department": "department",}},
	features: ["alert_management"]
};


async function renderComponent() {
	await render(hbs`<Admin::Itom::AlertActions
	@model     			= {{this.model}}
	@onUpdateModel 	= {{fn this.onUpdateModel}} />`);
}

module("Integration | Component | admin | alert-rule | view | alert-action", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	hooks.beforeEach(async function () {
		this.server.loadFixtures('alert_rules');
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
		const router = this.owner.lookup("router:main");
		router.setupRouter();
		const alertRule = await this.store.findRecord('alert-rule',11);

		setProperties(this, {
			model: alertRule,
			onUpdateModel: () => {}
		});
	});

	hooks.after(function () {
		this.owner.destroy("service:currentAccount");
	});

	test("it should display the alert rule action incident option selected", async function (assert) {
		// Act
		await renderComponent();

		// Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionDropDownChoiceSelectedText, this.intl.t('fs.ams.rules.form.actions.incidents.title'), "Alert Rule Action Options changed to incident.");

	});

	test("it should display the alert rule action alert fields", async function (assert) {
		const alertRule = await this.store.findRecord('alert-rule',12);

		setProperties(this, {
			model: alertRule,
			onUpdateModel: () => {}
		});
		// Act
		await renderComponent();

		// Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionDropDownChoiceSelectedText, this.intl.t('fs.ams.rules.form.mark_alert_as_resolved'), "Alert Rule Action Options changed to Alert - Mark alert as Resolved.");
	});


	test("it should display the alert rule action incident new fields on clicking on dropdown choice incident", async function (assert) {
		// Act
		await renderComponent();
		await VIEW_ALERT_RULE.actionDropDownOpen();
		await VIEW_ALERT_RULE.actionDropDownChoiceSelect();
		// Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionDropDownChoiceSelectedText, this.intl.t('fs.ams.rules.form.mark_alert_as_resolved'), "Alert Rule Action Options changed to incident.");

	});

	test("it should display the alert rule action incident new fields on clicking on dropdown choice Alert", async function (assert) {

		// Act
		await renderComponent();
		await VIEW_ALERT_RULE.actionDropDownOpen();
		await VIEW_ALERT_RULE.actionDropDownChoiceSelect();
		// Assert Keys
		assert.equal(VIEW_ALERT_RULE.actionDropDownChoiceSelectedText, this.intl.t('fs.ams.rules.form.mark_alert_as_resolved'), "Alert Rule Action Options changed to Alert.");

	});
})
