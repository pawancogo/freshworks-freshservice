import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import sinon from "sinon";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import advancedSettings from 'freshservice/tests/pages/components/admin/itom/alert-integrations/advanced-settings';


const ROUTER_STUB = {
	params: {
		integration_id: 1
	}
};

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module("Integration | Component | admin | itom | alert-integrations | advance settings", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount({ isSingleWsMode: false, currentWorkspaceId: 1 });
		let router = this.owner.lookup("router:main");
		this.store = this.owner.lookup('service:store');
		let record = this.server.create('integration');
		let stub = sinon.stub();
		const integration = await this.store.findRecord('integration', record.id);
		this.setProperties({
			model: integration,
			navigateOnSuccess: stub,
			navigateOnCancel: stub
		});
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		this.flashMessages = this.owner.lookup('service:flashMessages');
	});

	test("should render advanced settings with alert acknowledgment unchecked for alert integration", async function (assert) {

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{model}} @navigateOnSuccess={{navigateOnSuccess}} @navigateOnCancel={{navigateOnCancel}}/>`);
		await waitFor('.alert-integration-adv-settings', { timeout: 2000 });

		assert.equal(advancedSettings.titleText, `${this.intl.t('fs.ams.admin.alert_integration.advanced_settings.title')} | ${this.model.name}`, "Advanced settings title rendered properly");
		assert.equal(advancedSettings.subtitleText, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.helptext', {"app_name":"Freshservice"}), "Advanced settings helptext rendered properly");
		assert.equal(advancedSettings.reopenTitleText, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.reopen.title'), "Advanced settings reopen title rendered properly");
		assert.equal(advancedSettings.reopenHelptext1Text, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.reopen.reopen_timing_text', {"app_name":"Freshservice","count": ''}).slice(0, -2), "Advanced settings reopen helptext1 rendered properly");
		assert.equal(advancedSettings.reopenHelptext2Text, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.reopen.reopen_timing_text', {"app_name": "Freshservice","count": ''}).slice(-2), "Advanced settings reopen helptext2 rendered properly");
		assert.equal(advancedSettings.reopenHelptext3Text, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.reopen.reopen_ack_text'), "Advanced settings reopen helptext3 rendered properly");

		assert.equal(advancedSettings.reopenIntervalText, this.intl.t('fs.common.time_variants.minutes'), "Advanced settings reopen interval text rendered properly")
		assert.notOk(advancedSettings.isReopenAckChecked, "Advanced settings reopen checkbox is unchecked");

	});

	test("should render advanced settings with alert acknowledgment checked for alert integration", async function (assert) {

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{model}} @navigateOnSuccess={{navigateOnSuccess}} @navigateOnCancel={{navigateOnCancel}}/>`);
		await waitFor('.alert-integration-adv-settings', { timeout: 2000 })
		await advancedSettings.clickReopenCheckbox();

		assert.ok(advancedSettings.isReopenAckChecked, "Advanced settings reopen checkbox is checked");

	});

	test("should render advanced settings with changing alert reopen interval for alert integration", async function (assert) {

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{model}} @navigateOnSuccess={{navigateOnSuccess}} @navigateOnCancel={{navigateOnCancel}}/>`);
		await waitFor('.alert-integration-adv-settings', { timeout: 2000 })

		await advancedSettings.clickReopenDropdown();
		await advancedSettings.clickReopenDDFirstChoice();

		assert.equal(advancedSettings.reopenIntervalText, this.intl.t('fs.common.time_variants.minutes'), "Advanced settings reopen interval text rendered properly")

	});
	test('should test the new reopen interval case with less and greater than 60 minutes as input',async function(assert){
		const newInterval = 20;
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{model}} @navigateOnSuccess={{navigateOnSuccess}} @navigateOnCancel={{navigateOnCancel}}/>`);
		assert.ok(advancedSettings.isReOpenIntervalDropdownPresent);

		await advancedSettings.reOpenIntervalInput.fillInput(61);
		assert.ok(advancedSettings.saveBtn.isDisabled,"Save button is disabled");

		await advancedSettings.reOpenIntervalInput.fillInput(newInterval);
		assert.notOk(advancedSettings.saveBtn.isDisabled,"Save button is enabled");
		assert.equal(advancedSettings.errorMsg, '',"Error msg is displayed properly");

		await advancedSettings.saveBtn.click()
		assert.equal(advancedSettings.reOpenIntervalInput.value, newInterval, "Advanced settings reopen interval value updated properly")
	})

	test('if aggregation interval is displayed if erm is enabled',async function(assert){
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{this.model}} @navigateOnSuccess={{this.navigateOnSuccess}} @navigateOnCancel={{this.navigateOnCancel}}/>`);

		assert.equal(advancedSettings.aggregationTitleText, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.aggregation.title'), "Advanced settings aggregation title rendered properly");
		assert.equal(advancedSettings.aggregationHelptext1Text, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.aggregation.aggregation_timing_text', {"count": '|'}).split('|')[0], "Advanced settings aggregation helptext1 rendered properly");
		assert.equal(advancedSettings.aggregationHelptext2Text, this.intl.t('fs.ams.admin.alert_integration.advanced_settings.aggregation.aggregation_timing_text', {"count": '|'}).split('|')[1], "Advanced settings aggregation helptext2 rendered properly");
	})

	test('aggregation interval rendering and functionality',async function(assert){
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{this.model}} @navigateOnSuccess={{this.navigateOnSuccess}} @navigateOnCancel={{this.navigateOnCancel}}/>`);

		await advancedSettings.aggregationIntervalInput.fillInput(31);
		assert.ok(advancedSettings.saveBtn.isDisabled,"Save button is disabled");

		await advancedSettings.aggregationIntervalInput.fillInput(20);
		assert.notOk(advancedSettings.saveBtn.isDisabled,"Save button is enabled");
	})

	test('aggregation interval should be saved properly',async function(assert){
		stubCurrentAccount(TEST_ACCOUNT);

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings @model={{this.model}} @navigateOnSuccess={{this.navigateOnSuccess}} @navigateOnCancel={{this.navigateOnCancel}}/>`);
		await advancedSettings.aggregationIntervalInput.fillInput(20);
		await advancedSettings.saveBtn.click()

		assert.equal(this.model.advanced_settings.aggregation_interval, 20, "Advanced settings aggregation interval value updated properly")
	})
});
