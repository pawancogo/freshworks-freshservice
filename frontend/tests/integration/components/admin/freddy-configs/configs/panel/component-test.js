import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { FREDDY_CONFIGS } from 'freshservice/constants/admin/freddy-configs';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';

const STUB_ACCOUNT = {
	installedApps: {
		service_bot_slack: true,
		msteams: true
	},
	features: ['virtual_agent'],
	temp_features: ['servicebot_chatgpt'],
	accountData: { freddy_configs: {} }
};

const PANEL_TRANSLATIONS = {
	freddy_configs: {
		warning_message_for_va_summarize:
			'Setup {virtualAgent} to use conversational support. <a href="{url}" rel="noopener noreferrer" class="link" target="_blank">Setup Now</a>'
	},
	fs: {
		servicebot: {
			virtual_agent: 'virtual agent'
		}
	}
};

const PANEL_CONFIG_WITH_STATE = {
	name: 'freddy_insights',
	title: 'freddy_insights title',
	description: 'freddy_insights description'
}

const NOT_ALLOWED_SUB_CONFIG = {
	name: 'similar_incident_suggester',
	title: "similar incidents title",
	description: "similar incidents description",
	isHidden: true
}

module('Integration | Component | admin/freddy-configs/configs/panel', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks, PANEL_TRANSLATIONS);

	hooks.beforeEach(function(){
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.freddyConfigsData = this.owner.lookup('service:freddy-configs-data');
		this.freddyConfigsData.apiData = {};
		this.set('freddyConfigs', FREDDY_CONFIGS(this.intl, this.currentAccount, this.freddyConfigsData.apiData));
	});

  test('it renders parent config panel', async function(assert) {
		this.set('virtualAgentConfigs', this.freddyConfigs[0]);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.virtualAgentConfigs.name}}
			@configTitle = {{this.virtualAgentConfigs.title}}
			@configDescription = {{this.virtualAgentConfigs.description}}
			@subConfigs	= {{this.virtualAgentConfigs.subConfigs}}
		/>`);

		assert.ok(ConfigsPage.parentConfigPanel.isVisible, 'it renders parent config panel');
    const visibleSubConfigs = this.virtualAgentConfigs.subConfigs.filter(subConfig => !subConfig.isHidden);
		assert.equal(ConfigsPage.parentConfigPanel.subConfigsCount, visibleSubConfigs.length, 'it renders all sub configs');
  });

  test('it should not show state for VA panel', async function(assert) {
		this.set('virtualAgentConfigs', this.freddyConfigs[0]);
		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.virtualAgentConfigs.name}}
			@configTitle = {{this.virtualAgentConfigs.title}}
			@configDescription = {{this.virtualAgentConfigs.description}}
			@subConfigs	= {{this.virtualAgentConfigs.subConfigs}}
		/>`);
    assert.notOk(ConfigsPage.parentConfigPanel.isConfigStateVisible, 'it does not show config state');
  });

	test('it should not show sub configs', async function(assert) {
		this.set('config', this.freddyConfigs[1]);
		this.set('config.subConfigs', []);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.config.name}}
			@configTitle = {{this.config.title}}
			@configDescription = {{this.config.description}}
			@subConfigs	= {{this.config.subConfigs}}
		/>`);

		assert.notOk(ConfigsPage.parentConfigPanel.subConfigsCount, 'it does not show sub configs');
  });

	test('it should show state for the panels with flag attributes', async function(assert) {
		this.set('configs', PANEL_CONFIG_WITH_STATE);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.configs.name}}
			@configTitle = {{this.configs.title}}
			@configDescription = {{this.configs.description}}
			@subConfigs	= {{this.configs.subConfigs}}
		/>`);

		assert.ok(ConfigsPage.parentConfigPanel.isConfigStateVisible, 'it should show config state');
  });

	test('it should not render the sub-config if that is not allowed', async function(assert) {
		this.set('configs', PANEL_CONFIG_WITH_STATE);
		this.set('configs.subConfigs', [NOT_ALLOWED_SUB_CONFIG]);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.configs.name}}
			@configTitle = {{this.configs.title}}
			@configDescription = {{this.configs.description}}
			@subConfigs	= {{this.configs.subConfigs}}
		/>`);

		assert.notOk(ConfigsPage.parentConfigPanel.subConfigsCount, 'it should not render not allowed sub config');
  });
	test('it should render the beta tag if isInBeta config option is true', async function(assert) {
		this.set('configs', PANEL_CONFIG_WITH_STATE);
		// In stub: hasFreddyConfig('kbase_insights_beta_tag_disabled') checks this.kbase_insights_beta_tag_disabled_enabled
		this.currentAccount.kbase_insights_beta_tag_disabled_enabled = false;
		
		const isInBeta = !this.currentAccount.hasFreddyConfig('kbase_insights_beta_tag_disabled');
		this.set('configs.configOptions', {
			isInBeta: isInBeta
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.configs.name}}
			@configTitle = {{this.configs.title}}
			@configDescription = {{this.configs.description}}
			@subConfigs	= {{this.configs.subConfigs}}
			@configOptions = {{this.configs.configOptions}}
		/>`);

		assert.ok(ConfigsPage.parentConfigPanel.isBetaTagVisible, 'it should render the beta tag');
  });
	test('it should not render the beta tag if isInBeta config option is false', async function(assert) {
		this.set('configs', PANEL_CONFIG_WITH_STATE);
		// In stub: hasFreddyConfig('kbase_insights_beta_tag_disabled') checks this.kbase_insights_beta_tag_disabled_enabled
		this.currentAccount.kbase_insights_beta_tag_disabled_enabled = true;
		
		const isInBeta = !this.currentAccount.hasFreddyConfig('kbase_insights_beta_tag_disabled');
		this.set('configs.configOptions', {
			isInBeta: isInBeta
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::Panel
			@configName = {{this.configs.name}}
			@configTitle = {{this.configs.title}}
			@configDescription = {{this.configs.description}}
			@subConfigs	= {{this.configs.subConfigs}}
			@configOptions = {{this.configs.configOptions}}
		/>`);

		assert.notOk(ConfigsPage.parentConfigPanel.isBetaTagVisible, 'it should not render the beta tag');
  });
});
