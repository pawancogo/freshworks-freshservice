import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from "freshservice/tests/lib/intl";
import IntegrationsListPage from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations'

module('Integration | Component | admin | itom | alert-integrations | integrations', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	const TEST_ACCOUNT = {
		temp_features: ['esm_enhancements'],
		isSingleWsMode: false,
		incident_enabled_workspaces: [2],
		currentWorkspaceId: 2,
		isCurrentWsIncidentEnabled: () => true,
	};
	function createIntegrations(count){
		this.server.createList('integration', count);
	}

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:store');
	})

	test('renders no integrations list when monitoring tools(integrations) are not configured', async function (assert) {
		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations />`);

		assert.true(IntegrationsListPage.isNoIntegrationsFoundPresent, 'no integration found state rendered successfully');
		assert.true(IntegrationsListPage.addIntegrationBtn.URL.includes('/a/admin/itom/alert-integrations/sources'), 'Add monitoring tool button rendered with proper URL');
	});

	test('renders the list of integrations and pagination happened', async function (assert) {
		createIntegrations.call(this, 36);
		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations />`);
		assert.true(IntegrationsListPage.integrationListContainer.isPresent, 'component rendered successfully');

		assert.equal(IntegrationsListPage.integrationListContainer.integrations.length, 30, 'Integrations first page rendered successfully');

		await IntegrationsListPage.clickPaginationNextBtn();

		assert.equal(IntegrationsListPage.integrationListContainer.integrations.length, 6, 'Integrations second page has rendered successfully');

		assert.true(IntegrationsListPage.addIntegrationBtn.isPresent)
		assert.notOk(IntegrationsListPage.addIntegrationBtn.isDisabled)

		assert.notOk(IntegrationsListPage.ticketTypeDisabledBanner.isPresent, 'Banner for ticket type disabled should be hide when ticket type is enabled')
	});

	test('show banner if Incident type is disabled', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, isCurrentWsIncidentEnabled: () => false });

		await render(hbs`<Admin::Itom::AlertIntegrations::Integrations />`);
		assert.true(IntegrationsListPage.ticketTypeDisabledBanner.isPresent, 'Ticket type is disabled and banner for ticket type disabled is shown')
		assert.equal(IntegrationsListPage.ticketTypeDisabledBanner.text, this.intl.t('fs.ams.workspace.alert_management_banner', { 'ticket_attr': 'class="channel-link" target="_blank" rel="noopener noreferrer" href=/admin/templates/form_fields' }))
	});
});
