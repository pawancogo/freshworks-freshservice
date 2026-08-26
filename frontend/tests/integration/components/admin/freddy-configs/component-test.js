import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";



module('Integration | Component | admin/freddy-configs', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function(){
		stubCurrentAccount({
			subscription: {subscription_plan: 'Enterprise'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			isFreddyCopilotEnabled: false
		});
    this.currentAccount = this.owner.lookup('service:current-account');
    this.currentAccount.accountData={'freddy_configs': {}};
    this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
  })

  test('it should render "Buy Now" link when freddy copilot is disabled', async function(assert) {
    await render(hbs`<Admin::FreddyConfigs />`);
    assert.ok(ConfigsPage.isBuyFreddyAddonVisible, 'it should render "buy now" link when freddy copilot is disabled');
  });

  test('it should not render "Buy Now" link when freddy copilot is enabled', async function(assert) {
    this.currentAccount.isFreddyCopilotEnabled = true;
    await render(hbs`<Admin::FreddyConfigs />`);
    assert.notOk(ConfigsPage.isBuyFreddyAddonVisible,'it should not render "buy now" link when freddy copilot is enabled');
  });

	test('it passes fetched freddy-configs API data to configs and renders STS processing badge', async function (assert) {
		this.currentAccount.isFreddyCopilotEnabled = true;
		this.currentAccount.accountData = {
			freddy_configs: {
				similar_incident_suggester_enabled: true,
			},
		};
		this.currentAccount.hasFreddyConfig = () => true;
		this.currentAccount.temp_features = [
			...this.currentAccount.temp_features,
			'ai_copilot_sts_geo_slider',
		];

		this.server.get('/api/_/freddy-configs', () => ({
			configs: {
				similar_incident_suggester: true,
				sts_onboarded: false,
				available_copilot_license_count: 0,
			},
		}));

		await render(hbs`<Admin::FreddyConfigs />`);
		await waitFor('[data-test-id="similar-ticket-suggester-processing-badge"]', { timeout: 3000 });

		assert.dom('[data-test-id="similar-ticket-suggester-processing-badge"]').exists(
			'processing badge is shown after freddy-configs API response is consumed'
		);
	});

});