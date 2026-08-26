import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';

const CONVERSATIONAL_SUPPORT_TRANSLATIONS = {
	freddy_configs: {
		warning_message_for_va_summarize:
			'Setup {virtualAgent} to use conversational support. <a href="{url}" rel="noopener noreferrer" class="link" target="_blank">Setup Now</a>',
		ai_studio_channel_list_two: '{first} and {second}',
		ai_studio_channel_list_three: '{first}, {second} and {third}',
		ai_studio_partial_deploy_has:
			'Freddy AI Agent (Classic) is enabled only for {channelsWithClassicAgent}, as {channelsWithStudioAgent} already has an AI agent deployed from AI Agent Studio.',
		ai_studio_partial_deploy_have:
			'Freddy AI Agent (Classic) is enabled only for {channelsWithClassicAgent}, as {channelsWithStudioAgent} already have an AI agent deployed from AI Agent Studio.',
		ai_studio_slack_teams_conflict:
			'An AI agent in AI Agent Studio is already deployed on Slack and Microsoft Teams. Only one agent can be deployed per channel at a time.',
		ai_studio_channel_conflict:
			'An AI agent in AI Agent Studio is already deployed on Slack, Microsoft Teams and GChat. Only one agent can be deployed per channel at a time.'
	},
	fs: {
		common: {
			slack: 'Slack',
			ms_teams: 'Microsoft Teams',
			gchat: 'GChat'
		},
		servicebot: {
			virtual_agent: 'virtual agent'
		}
	}
};

const DEFAULT_TEMP_FEATURES = ['servicebot_chatgpt'];

function createAccountStub(overrides = {}) {
	const { installedApps: installedAppsOverrides = {}, accountData: accountDataOverrides = {}, ...rest } = overrides;

	return {
		accountData: {
			freddy_configs: { va_summarize_enabled: true },
			...accountDataOverrides
		},
		installedApps: {
			service_bot_slack: false,
			msteams: false,
			service_bot_gchat: false,
			...installedAppsOverrides
		},
		features: ['virtual_agent'],
		temp_features: [...DEFAULT_TEMP_FEATURES],
		...rest
	};
}

function stubConversationalSupportAccount(overrides = {}) {
	stubCurrentAccount(createAccountStub(overrides));
}

const RENDER_COMPONENT = hbs`<Admin::FreddyConfigs::AdditionalConfigs::ConversationalSupport @configName="va_summarize" />`;

const ALL_CHANNELS_DEPLOYED = {
	ai_agent_deployed_channels: {
		slack: true,
		msteams: true,
		gchat: true,
		support_portal: false
	}
};

function withConversationalSupportEnabled(account) {
	account.accountData = {
		...account.accountData,
		freddy_configs: { va_summarize_enabled: true }
	};
}

function withConversationalSupportDisabled(account) {
	account.accountData = {
		...account.accountData,
		freddy_configs: { va_summarize_enabled: false }
	};
}

module('Integration | Component | FreddyConfigsConversationalSupportComponent', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, CONVERSATIONAL_SUPPORT_TRANSLATIONS);

	hooks.beforeEach(function () {
		stubConversationalSupportAccount();
		this.currentAccount = this.owner.lookup('service:current-account');
		this.freddyConfigsData = this.owner.lookup('service:freddy-configs-data');
		this.freddyConfigsData.apiData = {};
	});

	hooks.afterEach(function () {
		this.freddyConfigsData.apiData = {};
	});

	test('it should render "Set now" link when slack and ms-teams is not installed', async function (assert) {
		await render(RENDER_COMPONENT);
		assert.ok(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is shown when collaboration apps are not installed'
		);
	});

	test('it should not render "Set now" link when any of slack or msteams is installed', async function (assert) {
		this.currentAccount.installedApps.service_bot_slack = true;
		await render(RENDER_COMPONENT);
		assert.notOk(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is hidden when slack is installed'
		);
	});

	test('it should not render "Set now" link when msteams and slack is installed', async function (assert) {
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;
		await render(RENDER_COMPONENT);
		assert.notOk(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is hidden when both slack and msteams are installed'
		);
	});

	test('it should render AI Agent Studio conflict message when toggled on and slack and msteams are deployed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;

		await render(RENDER_COMPONENT);

		assert.ok(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is shown when toggled on and slack and msteams are deployed via AI Agent Studio'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is not shown when collaboration apps are installed'
		);
	});

	test('it should render AI Agent Studio conflict message when toggled on, gchat flags are on, and all three channels are deployed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.currentAccount.temp_features = [
			'conversational_support_in_gchat_channel',
			'exai_gchat_integration_exception',
			'servicebot_chatgpt'
		];
		this.freddyConfigsData.apiData = ALL_CHANNELS_DEPLOYED;
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;
		this.currentAccount.installedApps.service_bot_gchat = true;

		await render(RENDER_COMPONENT);

		assert.ok(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is shown when toggled on and all channels are deployed via AI Agent Studio'
		);
	});

	test('it should not render AI Agent Studio conflict message when msteams is not deployed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: false, msteams: false, gchat: true, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;

		await render(RENDER_COMPONENT);

		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is hidden when msteams is not deployed'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible,
			'partial deploy message is hidden when no relevant channel has an AI Studio agent'
		);
	});

	test('it should render partial AI Agent Studio message when toggled on and only slack is deployed with gchat flags on', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.currentAccount.temp_features = [
			'conversational_support_in_gchat_channel',
			'exai_gchat_integration_exception',
			'servicebot_chatgpt'
		];
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: false, gchat: false, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;

		await render(RENDER_COMPONENT);

		assert.ok(
			ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible,
			'partial deploy message is shown when toggled on and only slack has an AI Studio agent'
		);
		assert.strictEqual(
			ConfigsPage.additionalConfigs.partialAiAgentDeploymentMessageText,
			'Freddy AI Agent (Classic) is enabled only for Microsoft Teams and GChat, as Slack already has an AI agent deployed from AI Agent Studio.',
			'partial deploy message lists enabled and deployed channels correctly'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'full conflict message is not shown for partial deployment'
		);
	});

	test('it should render partial AI Agent Studio message when toggled on and msteams and gchat are deployed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.currentAccount.temp_features = [
			'conversational_support_in_gchat_channel',
			'exai_gchat_integration_exception',
			'servicebot_chatgpt'
		];
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: false, msteams: true, gchat: true, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;
		this.currentAccount.installedApps.service_bot_gchat = true;

		await render(RENDER_COMPONENT);

		assert.ok(ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible);
		assert.strictEqual(
			ConfigsPage.additionalConfigs.partialAiAgentDeploymentMessageText,
			'Freddy AI Agent (Classic) is enabled only for Slack, as Microsoft Teams and GChat already have an AI agent deployed from AI Agent Studio.'
		);
	});

	test('it should render partial AI Agent Studio message when toggled on, only slack is deployed, and gchat flags are off', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: false, gchat: true, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;

		await render(RENDER_COMPONENT);

		assert.ok(ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible);
		assert.strictEqual(
			ConfigsPage.additionalConfigs.partialAiAgentDeploymentMessageText,
			'Freddy AI Agent (Classic) is enabled only for Microsoft Teams, as Slack already has an AI agent deployed from AI Agent Studio.'
		);
	});

	test('it should not render partial AI Agent Studio message when no collaboration app is installed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: false, gchat: false, support_portal: false }
		};

		await render(RENDER_COMPONENT);

		assert.notOk(
			ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible,
			'partial deploy message is hidden when VA is not installed'
		);
		assert.ok(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is shown instead'
		);
	});

	test('it should not render partial or conflict messages when conversational support is toggled off', async function (assert) {
		withConversationalSupportDisabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;

		await render(RENDER_COMPONENT);

		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is hidden when conversational support is toggled off'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible,
			'partial deploy message is hidden when conversational support is toggled off'
		);
	});

	test('it should still render setup VA message when conversational support is toggled off', async function (assert) {
		withConversationalSupportDisabled(this.currentAccount);

		await render(RENDER_COMPONENT);

		assert.ok(
			ConfigsPage.additionalConfigs.isSetupVAMessageVisible,
			'setup VA message is not gated by conversational support toggle state'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isPartialAiAgentDeploymentMessageVisible,
			'partial deploy message remains hidden when toggled off'
		);
		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message remains hidden when toggled off'
		);
	});

	test('it updates AI Agent Studio inline messages when freddyConfigRolloutToggle is dispatched', async function (assert) {
		withConversationalSupportDisabled(this.currentAccount);
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;

		await render(RENDER_COMPONENT);

		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is hidden before toggle on'
		);

		window.dispatchEvent(
			new CustomEvent('freddyConfigRolloutToggle', {
				detail: { configName: 'va_summarize', state: true }
			})
		);
		await settled();

		assert.ok(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message appears after toggle on'
		);

		window.dispatchEvent(
			new CustomEvent('freddyConfigRolloutToggle', {
				detail: { configName: 'va_summarize', state: false }
			})
		);
		await settled();

		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is hidden after toggle off'
		);
	});

	test('it should not render AI Agent Studio conflict message when gchat flags are on but gchat is not deployed', async function (assert) {
		withConversationalSupportEnabled(this.currentAccount);
		this.currentAccount.temp_features = [
			'conversational_support_in_gchat_channel',
			'exai_gchat_integration_exception',
			'servicebot_chatgpt'
		];
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false, support_portal: false }
		};

		await render(RENDER_COMPONENT);

		assert.notOk(
			ConfigsPage.additionalConfigs.isAiAgentStudioConflictMessageVisible,
			'conflict message is hidden when gchat is required but not deployed'
		);
	});
});
