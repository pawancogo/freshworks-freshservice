import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import AuthorizationDetailsPage from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/authorization-details'
import { getAttrForLink } from 'freshservice/utils/common';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';

module('Integration | Component | admin | itom | alert-integrations | integrations | manage-integrations | authorization-details', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	async function renderComponent() {
		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::AuthorizationDetails
			@isListPage={{this.isListPage}} @includeMonitorAlertsNotes={{this.includeMonitorAlertsNotes}} @integration={{this.integration}}/>`);
	}

	const knowMoreLink = getAttrForLink(SUPPORT_ARTICLE_LINKS.INTEGRATION, 'bold', true);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('sources');
		this.store = this.owner.lookup('service:store');
		const record = this.server.create('integration', 'withAuthHeader');
		const integration = await this.store.findRecord('integration', record.id);
		// Set the integration property of the this context
		this.includeMonitorAlertsNotes = false;
		set(this, 'integration', integration);
	});

	test("check Authorization header title and its value when authType is not email", async function (assert) {
		// Render the component
		await renderComponent.call(this);

		// Check if the component is rendered successfully
		assert.ok(AuthorizationDetailsPage.isPresent, "component rendered successfully");
		assert.equal(AuthorizationDetailsPage.authCopyBtns.length, 2, "Two copy buttons are rendered");
		assert.equal(AuthorizationDetailsPage.detailsPage.authDetailsHeading.authDetailsTitle.text, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.title'), "Authorization Title has rendered properly");
		await selectChoose(AuthorizationDetailsPage.selectAuthType.scope, this.intl.t('fs.ams.admin.integration.steps.step4-content.params'));
		const authParamValue = `${this.integration.settings.url}?auth-key=${this.integration.settings.auth_key}`
		assert.equal(AuthorizationDetailsPage.authorization.content, authParamValue, "Authorization Param value was displyed as expected");
		assert.equal(AuthorizationDetailsPage.authCopyBtns.length, 1, "Single copy button is rendered");
		assert.ok(AuthorizationDetailsPage.detailsPage.authDetailsHeading.authDetailsLearnHowHeaderLink.isPresent, "support link for the integration is rendered as expected");
	})

	test("check Authorization banner, header title and its value when authType is email", async function (assert) {
		const integrationRecord = this.server.create('integration', {}, 'withEmail');
		const integration = await this.store.findRecord('integration', integrationRecord.id);
		set(this, 'integration', integration);

		// Render the component
		await renderComponent.call(this);

		assert.equal(AuthorizationDetailsPage.authorization.label, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.email'), "Authorization Label was displyed as expected");
		assert.equal(AuthorizationDetailsPage.authorization.content, this.integration.email, "Authorization Content was displyed as expected");
		assert.equal(AuthorizationDetailsPage.alertBanner.content, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.banner.email_receive_only', { know_more_attr: knowMoreLink }), "Banner message is rendered as expected");
	})

	test('check banner message in list page', async function (assert) {
		set(this, 'isListPage', true);
		// Render the component
		await renderComponent.call(this);

		assert.ok(AuthorizationDetailsPage.isPresent, "component rendered successfully");
		assert.equal(AuthorizationDetailsPage.alertBanner.content, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.banner.receive_only', { know_more_attr: knowMoreLink }), "Banner message is rendered as expected");
	});

	test('check banner message in details page when it is not email integration', async function (assert) {
		// Render the component
		await renderComponent.call(this);

		assert.ok(AuthorizationDetailsPage.isPresent, "component rendered successfully");
		assert.equal(AuthorizationDetailsPage.alertBanner.content, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.banner.receive_only', { know_more_attr: knowMoreLink }), "Banner message is rendered as expected");
	});

	test('check banner message if includeMonitorAlertsNotes is false', async function (assert) {
		set(this.integration, 'includeMonitorAlertsNotes', true);
		await renderComponent.call(this);

		assert.equal(AuthorizationDetailsPage.alertBanner.content, this.intl.t('fs.ams.admin.alert_integration.manage.authorization_details.banner.receive_only', { know_more_attr: knowMoreLink }), "Banner message is rendered as expected");
	});

	test('check banner message in list page when integration is in error state', async function (assert) {
		const integrationRecord = this.server.create('integration', 'withErrorRunningState', { alerts: true });
		const integration = await this.store.findRecord('integration', integrationRecord.id);
		setProperties(this, {
			integration,
			isListPage: true
		})
		// Render the component
		await renderComponent.call(this);
		const learnHowLink = getAttrForLink(this.integration.supportLink, 'bold', true);

		assert.ok(AuthorizationDetailsPage.isPresent, "component rendered successfully");
		assert.ok(AuthorizationDetailsPage.alertBanner.isErrorBanner, "Error banner is rendered as expected");
		assert.equal(AuthorizationDetailsPage.alertBanner.content, this.intl.t(`fs.ams.admin.alert_integration.manage.authorization_details.state_msg.${this.integration.runningState}`, { learn_how_attr: learnHowLink }), "Banner message is rendered as expected");
	});

	test('should render the learn how link in the footer in list page', async function (assert) {
		set(this, 'isListPage', true);
		// Render the component
		await renderComponent.call(this);
		assert.ok(AuthorizationDetailsPage.listPage.authDetailsLearnHowFooterLink.isPresent, "Learn how link is rendered in the footer");
		assert.notOk(AuthorizationDetailsPage.detailsPage.authDetailsHeading.authDetailsLearnHowHeaderLink.isPresent, "Learn how link is not rendered in the header");
	});

	test('should render the learn how link in the header in details page', async function (assert) {
		// Render the component
		await renderComponent.call(this);
		assert.ok(AuthorizationDetailsPage.detailsPage.authDetailsHeading.authDetailsLearnHowHeaderLink.isPresent, "Learn how link is rendered in the header");
		assert.notOk(AuthorizationDetailsPage.listPage.authDetailsLearnHowFooterLink.isPresent, "Learn how link is not rendered in the footer");
	});
});
