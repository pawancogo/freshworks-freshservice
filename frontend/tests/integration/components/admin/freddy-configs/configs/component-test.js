import { module, test } from 'qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { FREDDY_CONFIGS } from 'freshservice/constants/admin/freddy-configs';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const ACCOUNT_WITHOUT_SKILL_FEATURE = {
	features: ["virtual_agent", "freddy_skillsets"],
	hasFreddyInsightFeatureEnabled: true,
	temp_features: ['itsm_irp_agent_skills','freddy_skillsets'],
	skipFreddyAddonCheck: true,
	accountData: { 'freddy_configs': {} },
	hasFreddyConfig: () => true

}

const ACCOUNT_WITHOUT_SKILLSET_FEATURE = {
	features: ["virtual_agent", "skill_based_routing"],
	hasFreddyInsightFeatureEnabled: true,
	temp_features: ['itsm_irp_agent_skills'],
	skipFreddyAddonCheck: true,
	accountData: { 'freddy_configs': {} },
	hasFreddyConfig: () => true,
	subscription: {
		subscription_plan: 'Enterprise'
	}
};

const TEST_ACCOUNT_WITHOUT_INSIGHTS_FEATURES = {
	features: ['virtual_agent'],
	temp_features: [],
	accountData: { freddy_configs: {} }
};

function allowedPanelCount(intl, currentAccount, apiData = {}) {
	return FREDDY_CONFIGS(intl, currentAccount, apiData).filter((panel) => panel.allowed).length;
}

function insightsPanelAllowed(intl, currentAccount, apiData = {}) {
	return FREDDY_CONFIGS(intl, currentAccount, apiData)
		.find((panel) => panel.name === 'freddy_insights_section')?.allowed;
}

module('Integration | Component | admin/freddy-configs/configs', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	const STUB_ACCOUNT = {
		features: ["virtual_agent", "skill_based_routing", "freddy_skillsets"],
		hasFreddyInsightFeatureEnabled: true,
		temp_features: ['itsm_irp_agent_skills', 'freddy_skillsets'],
		skipFreddyAddonCheck: true,
		accountData: {'freddy_configs': {}},
		hasFreddyConfig: () => true,
		subscription: {
			subscription_plan: 'Enterprise'
		}
	};

	hooks.beforeEach(function(){
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.freddyConfigsData = this.owner.lookup('service:freddy-configs-data');
		this.freddyConfigsData.apiData = {};
		this.set('configsData', {});
		this.set('freddyConfigs', FREDDY_CONFIGS(this.intl, this.currentAccount, this.freddyConfigsData.apiData));
	});

  test('it renders', async function(assert) {

    await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);

		assert.ok(ConfigsPage.freddyConfigs.isVisible, 'it renders');
  });

  test('it renders all configurations', async function(assert) {
		const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);

    await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);
		assert.equal(
			ConfigsPage.freddyConfigs.parentConfigPanelsCount,
			expectedPanelCount,
			'it renders all allowed configuration panels'
		);
  });

	test('it should not render VA Panel, if virtual_agent feature is not enabled', async function(assert) {
		this.currentAccount.features = ['skill_based_routing', 'freddy_skillsets'];
		const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);

		await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);
		assert.equal(
			ConfigsPage.freddyConfigs.parentConfigPanelsCount,
			expectedPanelCount,
			'it does not render the virtual agent panel when the feature is disabled'
		);
  });

  test('it should render Freddy AI Insights Panel, if insight feature is enabled', async function(assert) {
		const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);

    await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);
		assert.ok(
			insightsPanelAllowed(this.intl, this.currentAccount, this.freddyConfigsData.apiData),
			'insights panel is allowed when freddy_insights_feature is enabled'
		);
		assert.equal(
			ConfigsPage.freddyConfigs.parentConfigPanelsCount,
			expectedPanelCount,
			'it renders all allowed configuration panels'
		);
  });

  test('it should not render Freddy AI Insights Panel, if insight feature is not enabled', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_INSIGHTS_FEATURES);
		this.currentAccount = this.owner.lookup('service:current-account');
		const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);

    await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);
		assert.notOk(
			insightsPanelAllowed(this.intl, this.currentAccount, this.freddyConfigsData.apiData),
			'insights panel is not allowed when freddy_insights_feature is disabled'
		);
		assert.equal(
			ConfigsPage.freddyConfigs.parentConfigPanelsCount,
			expectedPanelCount,
			'it does not render the Freddy AI Insights panel when the insight feature is disabled'
		);
  });
  
  test('it should not render skill setting, if skill feature is not enabled', async function (assert) {
	stubCurrentAccount(ACCOUNT_WITHOUT_SKILL_FEATURE);
	this.currentAccount = this.owner.lookup('service:current-account');
	const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);
	
	await render(hbs`
		<Admin::FreddyConfigs::Configs
			@configsData={{this.configsData}}
		/>
	`);
	assert.equal(
		ConfigsPage.freddyConfigs.parentConfigPanelsCount,
		expectedPanelCount,
		'it does not render the skills panel when the skill feature is disabled'
	);

	});

	test('it should not render skillset setting, if skillset feature is not enabled', async function (assert) {
	stubCurrentAccount(ACCOUNT_WITHOUT_SKILLSET_FEATURE);
	this.currentAccount = this.owner.lookup('service:current-account');
	const expectedPanelCount = allowedPanelCount(this.intl, this.currentAccount, this.freddyConfigsData.apiData);
	
	await render(hbs`
		<Admin::FreddyConfigs::Configs
			@configsData={{this.configsData}}
		/>
	`);
	assert.equal(
		ConfigsPage.freddyConfigs.parentConfigPanelsCount,
		expectedPanelCount,
		'it does not render the skillset panel when the skillset feature is disabled'
	);

	});

	test('it recomputes configs from freddy-configs-data.apiData and shows STS processing badge', async function (assert) {
		this.currentAccount.isFreddyCopilotEnabled = true;
		this.currentAccount.hasFreddyConfig = () => true;
		this.currentAccount.accountData = {
			freddy_configs: {
				similar_incident_suggester_enabled: true,
			},
		};
		this.currentAccount.temp_features = [
			...this.currentAccount.temp_features,
			'ai_copilot_sts_geo_slider',
		];

		this.owner.lookup('service:freddy-configs-data').setApiData({
			similar_incident_suggester: true,
			sts_onboarded: false,
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs
				@configsData={{this.configsData}}
			/>
		`);

		assert.dom('[data-test-id="similar-ticket-suggester-processing-badge"]').exists(
			'processing badge when shouldShowStsProcessingBadge(account, freddyConfigsData.apiData) is true',
		);
	});
});
