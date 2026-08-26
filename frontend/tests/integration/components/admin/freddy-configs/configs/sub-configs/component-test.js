import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';
import Response from "ember-cli-mirage/response";
import sinon from "sinon";

const ACCOUNT_TEMP_FEATURES = ['servicebot_chatgpt', 'solution_article_generator'];

const STUB_ACCOUNT = {
  overrideAccountAttribute: () => {/*do nothing*/},
  installedApps:{
    msteams: true
  },
  temp_features: ['servicebot_chatgpt', 'solution_article_generator'],
	features: ["virtual_agent"]
};

const MOCK_SUB_CONFIG ={
	name: 'va_summarize',
	title: "VA summarize title",
	description: "VA summarize description",
	configOptions: {
		hideWhenDeactivated: true,
		renderComponentPath: 'admin/freddy-configs/additional-configs/ticket-field-suggester'
	}
}

const SA_SUB_CONFIG_MOCK = {
	name: 'sa_generator',
	title: "Solution Article Generator",
	description: "Solution article generator description",
	isHidden: false,
}

const KBASE_INSIGHTS_SUB_CONFIG_MOCK = {
	name: 'kbase_insights',
	title: "KBase Insights",
	description: "KBase insights description",
	isHidden: false,
	configOptions: {
		hintMessage: 'Topic recommendations will be available after X hours'
	}
};

module('Integration | Component | admin/freddy-configs/configs/sub-config', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(){
		this.set('isVANotInstalled', false);
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData={'freddy_configs':{"va_summarize_enabled": true}};
		this.set('config', MOCK_SUB_CONFIG);
	})

	test('it should show deactivated state if VA is not installed', async function(assert) {
		this.set('isVANotInstalled', true);
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES; //Should show deactivated state even if config feature is enabled

		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@disabled={{this.isVANotInstalled}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleDisabled, 'it should disable toggle');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should be toggled off');
  });

	test('it should show respective state if config feature is enabled', async function(assert) {
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@disabled={{this.isVANotInstalled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.ok(ConfigsPage.configState.isToggledOn, 'it should be toggled on');
  });


	test('it should show respective additional config if render component is present', async function(assert) {
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@configOptions={{this.config.configOptions}}
			@disabled={{this.isVANotInstalled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.ok(ConfigsPage.subConfigs.isAdditionalConfigVisible, 'it should render additional config');
  });

	test('it should not render respective additional config if config is deactivated', async function(assert) {
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES;
		this.set('isVANotInstalled', true);
		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@configOptions={{this.config.configOptions}}
			@disabled={{this.isVANotInstalled}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleDisabled, 'it should disable toggle');
		assert.notOk(ConfigsPage.subConfigs.isAdditionalConfigVisible, 'it should not render additional config');
  });

	test('it shows processing badge with info icon when configOptions.showProcessingBadge is true', async function (assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			isFreddyCopilotEnabled: true,
			geo_limitation_consent_enabled: true,
			temp_features: [...STUB_ACCOUNT.temp_features, 'ai_copilot_sts_geo_slider'],
		});
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData = { freddy_configs: { similar_incident_suggester_enabled: true } };
		this.owner.lookup('service:freddy-configs-data').setApiData({
			sts_onboarded: false,
			similar_incident_suggester: true,
		});

		this.set('config', {
			name: 'similar_incident_suggester',
			title: 'Similar Ticket Suggester',
			description: 'Processing state',
			configOptions: {
				showProcessingBadge: true,
			},
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::SubConfig
				@configName={{this.config.name}}
				@configTitle={{this.config.title}}
				@configDescription={{this.config.description}}
				@configOptions={{this.config.configOptions}}
				@disabled={{false}}
			/>
		`);

		assert.dom('[data-test-id="similar-ticket-suggester-processing-badge"]').exists('processing badge is visible');
		assert
			.dom('[data-test-id="similar-ticket-suggester-processing-badge"] .ember-svg')
			.exists('info icon is rendered inside badge');
	});

	test('it hides processing badge when configOptions.showProcessingBadge is false', async function (assert) {
		stubCurrentAccount({
			...STUB_ACCOUNT,
			isFreddyCopilotEnabled: true,
			geo_limitation_consent_enabled: true,
			temp_features: [...STUB_ACCOUNT.temp_features, 'ai_copilot_sts_geo_slider'],
		});
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData = { freddy_configs: { similar_incident_suggester_enabled: true } };
		this.owner.lookup('service:freddy-configs-data').setApiData({
			sts_onboarded: true,
			similar_incident_suggester: true,
		});

		this.set('config', {
			name: 'similar_incident_suggester',
			title: 'Similar Ticket Suggester',
			description: 'Processing state',
			configOptions: {
				showProcessingBadge: false,
			},
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::SubConfig
				@configName={{this.config.name}}
				@configTitle={{this.config.title}}
				@configDescription={{this.config.description}}
				@configOptions={{this.config.configOptions}}
				@disabled={{false}}
			/>
		`);

		assert.dom('[data-test-id="similar-ticket-suggester-processing-badge"]').doesNotExist('processing badge is hidden');
	});

  module('Sub-config deactivated/activated on freddy copilot addon availability', function(hooks) {

	hooks.beforeEach(function(){
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData={'freddy_configs': {"sa_generator_enabled": true}};
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES;
		this.set('config', SA_SUB_CONFIG_MOCK);
	})

  test('it should show deactivated state if freddy copilot addon is not enabled', async function(assert) {
		this.set('isDisabled', true);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@disabled={{this.isDisabled}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleDisabled, 'it should disable toggle');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should not be toggled on');
  });

  test('it should show activated state if freddy copilot addon is enabled', async function(assert) {
		this.set('isDisabled', false);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::SubConfig
			@configName={{this.config.name}}
			@configTitle={{this.config.title}}
			@configDescription={{this.config.description}}
			@disabled={{this.isDisabled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.ok(ConfigsPage.configState.isToggledOn, 'it should be toggled on');
  });

});

module('Sub-config deactivated/activated on freddy copilot addon availability - kbase_insights_v2', function(hooks) {
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(){
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.accountData={'freddy_configs': {"kbase_insights_config": true, "kbase_insights_toggle_eligible": true}};
		this.currentAccount.temp_features = ACCOUNT_TEMP_FEATURES;
		this.set('config', KBASE_INSIGHTS_SUB_CONFIG_MOCK);
	});

	test('it should show deactivated state if freddy copilot addon is not enabled', async function(assert) {
		this.set('isDisabled', true);

		await render(hbs`
			<Admin::FreddyConfigs::Configs::SubConfig
				@configName={{this.config.name}}
				@configTitle={{this.config.title}}
				@configDescription={{this.config.description}}
				@disabled={{this.isDisabled}}
			/>
		`);

		assert.ok(ConfigsPage.configState.isToggleDisabled, 'it should disable toggle');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should not be toggled on');
	});

	test('it should show activated state if freddy copilot addon is enabled', async function(assert) {
		this.set('isDisabled', false);

		await render(hbs`
			<Admin::FreddyConfigs::Configs::SubConfig
				@configName={{this.config.name}}
				@configTitle={{this.config.title}}
				@configDescription={{this.config.description}}
				@disabled={{this.isDisabled}}
			/>
		`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.ok(ConfigsPage.configState.isToggledOn, 'it should be toggled on');
	});

	test('it should call updateModalConfig once when toggle is clicked', async function (assert) {
		this.set('isDisabled', false);
		this.server.put('/api/_/freddy-configs', () => {
			return new Response(200, {}, {});
		});

		// Create a custom component class that extends the original and tracks calls
		const updateModalConfigSpy = sinon.spy();
		const OriginalComponent = this.owner.resolveRegistration('component:admin/freddy-configs/configs/sub-config');
		
		class TestableSubConfigComponent extends OriginalComponent {
			updateModalConfig(value) {
				updateModalConfigSpy(value);
				return super.updateModalConfig(value);
			}
		}
		
		// Override the original component registration for this test
		this.owner.register('component:admin/freddy-configs/configs/sub-config', TestableSubConfigComponent);

		await render(hbs`
			<Admin::FreddyConfigs::Configs::SubConfig
				@configName="virtual_agent_portal"
				@configTitle="Freddy AI Agent for Support Portal"
				@configDescription="Enable conversational help for employees on the support portal, replacing search"
				@disabled={{this.isDisabled}}
				@configOptions={{this.configOptions}}
			/>
			`);

		await ConfigsPage.configState.clickToggleButton();
		
		assert.ok(updateModalConfigSpy.calledOnce, 'updateModalConfig was called once');
	})

});

});
