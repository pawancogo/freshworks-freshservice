import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from "sinon";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import alertPayload from 'freshservice/tests/pages/components/admin/itom/alert-integrations/alert-payload';
import customAlertPayload from 'freshservice/tests/pages/components/admin/itom/alert-integrations/custom-alert-payload';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const ESM_TEST_ACCOUNT = {
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

module("Integration | Component | admin | itom | alert-integrations | alert-payload", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup("service:store");
		this.integrationService = this.owner.lookup('service:alert-integration');
		this.server.loadFixtures('sources');
		//eslint-disable-next-line
		this.router = this.owner.lookup("router:main");
		this.router.currentRoute = {
			queryParams: {}
		}
		this.router.setupRouter();
		const record = this.server.create('Integration', { sourceName: "Applications Manager", source_id: 12 })
		let stub = sinon.stub();
		const integration = await this.store.findRecord('integration', record.id);
		setProperties(this, {
			model: integration,
			navigateOnSuccess: stub,
			navigateOnCancel: stub
		});
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
		});
	})

	hooks.afterEach(function () {
		this.owner.destroy('service:store');
		this.owner.destroy('router:main');
	})

	test("should render alert payload for alert integration", async function (assert) {

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AlertPayload @model={{this.model}} @navigateOnSuccess={{this.navigateOnSuccess}} @navigateOnCancel={{this.navigateOnCancel}}/>`);

		assert.equal(alertPayload.titleText, `${this.intl.t('fs.ams.admin.alert_integration.alert_payload.title')} | ${this.model.name}`, "Alert payload title rendered properly");
		assert.equal(alertPayload.integrationNameText, this.model.name, "Alert payload title rendered properly");
		assert.ok(alertPayload.contentText, "Alert payload content rendered properly");

	});

	test("should render custom alert payload for alert ingestion", async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5 });
		const integration = await this.store.findRecord('integration', record.id);
		set(this, 'model', integration);
		const successFlash = spyFlashMessage('success');
		const payloadInput = JSON.stringify({"key":"value"});

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AlertPayload @model={{this.model}} @navigateOnSuccess={{this.navigateOnSuccess}} @navigateOnCancel={{this.navigateOnCancel}}/>`);

		assert.equal(customAlertPayload.integrationNameText, this.model.name, "Config payload integration name rendered properly");
		assert.equal(customAlertPayload.titleText, `${this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.configure_title')} | ${this.model.name}`, "Config payload title rendered properly");
		assert.equal(customAlertPayload.helptext1Text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.configure_info_points.1'), "Config payload helptext1 rendered properly");
		assert.equal(customAlertPayload.helptext2Text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.configure_info_points.2'), "Config payload helptext2 rendered properly");
		assert.equal(customAlertPayload.externalLinkText, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.external_link'), "Config payload external link rendered properly");
		await customAlertPayload.fillInCustomPayload(payloadInput);
		await customAlertPayload.savePayload();
		assert.ok(successFlash.calledWith(this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.saved')), 'custom payload is saved successfully');
		assert.equal(customAlertPayload.customPayloadText, payloadInput, 'custom payload is saved successfully as per given input');
	});
});
