import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';
import ServicebotSettingsPage from 'freshservice/tests/pages/components/admin/servicebot/settings-page';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { SERVICEBOT_APP_CONSTANTS } from  'freshservice/constants/admin/servicebot/app_constants';
import { CONFIG_DATA } from 'freshservice/utils/modules/servicebot/get-config-details';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { A } from '@ember/array';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import FeatureUpgrade from 'freshservice/tests/pages/components/admin/servicebot/feature-upgrade';
import sinon from 'sinon';
import { APP_TYPE as MS_TEAMS_APP_TYPE, TEAMS_FEATURES_RENDER_ORDER, APP_SCREENSHOTS as MS_TEAMS_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/msteams';
import {
	APP_TYPE as SLACK_APP_TYPE,
	SLACK_FEATURES_RENDER_ORDER,
	SLACK_APP_SCREENSHOTS
} from 'freshservice/constants/admin/servicebot/slack';
import {
	APP_TYPE as GCHAT_APP_TYPE,
	GCHAT_FEATURES_RENDER_ORDER,
	GCHAT_APP_SCREENSHOTS
} from 'freshservice/constants/admin/servicebot/gchat';

const ENTERPRISE_PLAN = {
	subscription: {
		subscription_plan: 'Enterprise'
	},
	temp_features: ['mee_legacy_va_migrate']
};

const GROWTH_PLAN = {
	subscription: {
		subscription_plan: 'Growth'
	}
};

const MSP_ACCOUNT = {
	...ENTERPRISE_PLAN,
	features: ['virtual_agent', 'msp_plugin']
};

function resetMsteamsModel(model) {
	model.ai_agent_deployed = false;
	model.virtual_agent_with_esm = true;

	const vaConfig = model.feature_configs.find((config) => config.name === 'virtual_agent');
	if (vaConfig?.configs) {
		vaConfig.configs.ml_suggestions = true;
		vaConfig.configs.legacy_va_customer = true;
		vaConfig.configs.opt_for_advance_va = false;
	}
}

function getVirtualAgentConfig() {
	return ServicebotSettingsPage.featureList.configs.findOneBy('name', 'virtual_agent-config-card');
}

module('Integration | Component | admin/servicebot/config-card', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs: {
			msteams: {
				toggle_msp_note: 'Not available in MSP mode',
				toggle_ai_agent_studio_deployed_note:
					'An AI agent in AI Agent Studio is already deployed on Microsoft Teams. Only one agent can be deployed per channel at a time.'
			},
			slack: {
				toggle_ai_agent_studio_deployed_note:
					'An AI agent in AI Agent Studio is already deployed on Slack. Only one agent can be deployed per channel at a time.'
			},
			gchat: {
				toggle_ai_agent_studio_deployed_note:
					'An AI agent in AI Agent Studio is already deployed on GChat. Only one agent can be deployed per channel at a time.'
			}
		}
	});

	function renderComponent(){
		return render(hbs`
			<Admin::Servicebot::ConfigCard
				@feature={{this.feature}}
				@model={{this.model}}
				@appType={{this.appType}}
				@apiMapping ={{get this.APIMappings feature}}
				@featureConfig = {{get this.appConfig feature}}
				@isInstallPage = {{this.isInstallPage}}
				@isSettingsPage = {{this.isSettingsPage}}
				@onVAToggleChange = {{this.onVAToggleChange}}
			/>
		`)
	}

	hooks.beforeEach(function(){
		stubCurrentAccount(ENTERPRISE_PLAN);
		this.model = A(settingsPageData).findBy('name', 'msteams');
		resetMsteamsModel(this.model);
		this.onToggle = ()=>{/*do nothing*/};
		this.intl = this.owner.lookup('service:intl');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.appConstants = SERVICEBOT_APP_CONSTANTS['msteams'](
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: {
					msteams: TEAMS_FEATURES_RENDER_ORDER
				},
				appScreenshots: {
					msteams: MS_TEAMS_SCREENSHOTS
				}
			}
		);
		this.app = this.appConstants.appDetails;
		this.APIMappings = this.appConstants.APIMappings;
		this.appConfig = CONFIG_DATA['msteams'](this.intl, this.currentAccount);
		this.appType = MS_TEAMS_APP_TYPE;
	})

	test('it should render config card', async function(assert) {
		this.feature = 'virtual_agent';
		await renderComponent();
		assert.ok(ServicebotInstallPage.configCard.isVisible, 'should render config card');
	});

	test('it renders virtual_agent config card when AI Agent Studio is enabled', async function(assert) {
		stubCurrentAccount({ ...ENTERPRISE_PLAN, chatAiAgentStudioEnabled: true });
		this.currentAccount = this.owner.lookup('service:current-account');
		this.appConstants = SERVICEBOT_APP_CONSTANTS['msteams'](
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: {
					msteams: TEAMS_FEATURES_RENDER_ORDER
				},
				appScreenshots: {
					msteams: MS_TEAMS_SCREENSHOTS
				}
			}
		);
		this.APIMappings = this.appConstants.APIMappings;
		this.appConfig = CONFIG_DATA['msteams'](this.intl, this.currentAccount);
		this.featuresToRender = this.appConstants.featureRenderOrder;

		assert.ok(
			this.appConstants.featureRenderOrder.includes('virtual_agent'),
			'featureRenderOrder includes virtual_agent when AI Agent Studio is enabled'
		);

		await render(hbs`
			{{#each this.featuresToRender as |feature|}}
				<Admin::Servicebot::ConfigCard
					@feature={{feature}}
					@model={{this.model}}
					@appType={{this.appType}}
					@apiMapping ={{get this.APIMappings feature}}
					@featureConfig = {{get this.appConfig feature}}
					@isInstallPage = {{this.isInstallPage}}
					@isSettingsPage = {{true}}
					@onVAToggleChange = {{this.onVAToggleChange}}
				/>
			{{/each}}
		`);

		assert.ok(
			document.querySelector('[data-test-id="virtual_agent-config-card"]'),
			'virtual_agent config card is present when AI Agent Studio is enabled'
		);
		assert.ok(
			document.querySelector('[data-test-id="collaborate-config-card"]'),
			'non-virtual_agent feature cards still render'
		);
	});

	test('it renders virtual_agent config card for slack when AI Agent Studio is enabled', async function (assert) {
		stubCurrentAccount({ ...ENTERPRISE_PLAN, chatAiAgentStudioEnabled: true });
		this.currentAccount = this.owner.lookup('service:current-account');
		this.model = A(settingsPageData).findBy('name', 'slack');
		this.appType = SLACK_APP_TYPE;
		const appConstants = SERVICEBOT_APP_CONSTANTS['slack'](
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: {
					slack: SLACK_FEATURES_RENDER_ORDER
				},
				appScreenshots: {
					slack: SLACK_APP_SCREENSHOTS
				}
			}
		);
		this.APIMappings = appConstants.APIMappings;
		this.appConfig = CONFIG_DATA['slack'](this.intl, this.currentAccount);
		this.featuresToRender = appConstants.featureRenderOrder;

		assert.ok(
			appConstants.featureRenderOrder.includes('virtual_agent'),
			'slack featureRenderOrder includes virtual_agent when AI Agent Studio is enabled'
		);

		await render(hbs`
			{{#each this.featuresToRender as |feature|}}
				<Admin::Servicebot::ConfigCard
					@feature={{feature}}
					@model={{this.model}}
					@appType={{this.appType}}
					@apiMapping ={{get this.APIMappings feature}}
					@featureConfig = {{get this.appConfig feature}}
					@isInstallPage = {{this.isInstallPage}}
					@isSettingsPage = {{true}}
					@onVAToggleChange = {{this.onVAToggleChange}}
				/>
			{{/each}}
		`);

		assert.ok(
			document.querySelector('[data-test-id="virtual_agent-config-card"]'),
			'slack: virtual_agent card is present when AI Agent Studio is enabled'
		);
	});

	test('it renders non-virtual_agent config card when AI Agent Studio is enabled', async function(assert) {
		stubCurrentAccount({ ...ENTERPRISE_PLAN, chatAiAgentStudioEnabled: true });
		this.currentAccount = this.owner.lookup('service:current-account');
		this.appConfig = CONFIG_DATA['msteams'](this.intl, this.currentAccount);
		this.feature = 'collaborate';
		this.isSettingsPage = true;
		await renderComponent();

		assert.ok(
			document.querySelector('.config-card-container'),
			'non-virtual_agent feature card still renders when AI Agent Studio is enabled'
		);
	});

	test('it should render toggled on state', async function(assert) {
		this.isInstallPage = true;
		this.feature = {
			name: 'virtual_agent',
			state: true
		};
		await renderComponent();
		assert.ok(ServicebotInstallPage.configCard.toggleBtn.isVisible, 'should render toggle');
		assert.ok(ServicebotInstallPage.configCard.toggleBtn.isToggledOn, 'should render toggled on state');
	});

	test('it should render active-by-default state', async function(assert) {
		this.model = A(settingsPageData).findBy('name', 'slack');
		this.appConstants = SERVICEBOT_APP_CONSTANTS['slack'](
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: {
					slack: SLACK_FEATURES_RENDER_ORDER
				},
				appScreenshots: {
					slack: SLACK_APP_SCREENSHOTS
				}
			}
		);
		this.appConfig = CONFIG_DATA['slack'](this.intl, this.currentAccount);

		this.isInstallPage = true;
		this.feature = {
			name: 'on_call_management',
			state: 'active-by-default',
			renderComponentPath: 'admin/servicebot/oncall-management'
		};
		await renderComponent();
		assert.notOk(ServicebotInstallPage.configCard.toggleBtn.isVisible, 'should render toggle');
		assert.ok(ServicebotInstallPage.configCard.isActiveStateVisible, 'should render active-by-default state');
	});

	test('it should render toggled off state', async function(assert) {
		this.feature = {
			name: 'virtual_agent',
			state: false
		};
		this.isInstallPage = true;
		await renderComponent();
		assert.ok(ServicebotInstallPage.configCard.toggleBtn.isVisible, 'should render toggle');
		assert.notOk(ServicebotInstallPage.configCard.toggleBtn.isToggledOn, 'should render toggled off state');
	});

	test('it should invoke onToggle prop with expected params when toggled', async function(assert) {
		const sinon = getSinonContext();
		sinon.stub(this, 'onToggle');
		this.isInstallPage = true;
		this.feature = {
			name: 'virtual_agent',
			state: true,
			onToggle: this.onToggle
		};
		await renderComponent();
		assert.ok(ServicebotInstallPage.configCard.toggleBtn.isVisible, 'should render toggle');
		assert.ok(ServicebotInstallPage.configCard.toggleBtn.isToggledOn, 'should render toggled on state');
		await ServicebotInstallPage.configCard.toggleBtn.click();
		assert.ok(this.onToggle.calledWith('virtual_agent', false), 'should invoke onToggle prop with expected params');
	});

	test('it should render settings page config cards with icons', async function(assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		await renderComponent();
		const configs = ServicebotSettingsPage.featureList.configs;
		const virtualAgentConfig = configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.featureIcon.isVisible, 'should render toggle');
	});

	test('it should render submodule details', async function(assert) {
		this.feature = 'virtual_agent';
		this.apiData = this.model.feature_configs.find(config => config.name === this.feature).configs;
		this.apiData.opt_for_advance_va = true;
		this.apiData.ml_suggestions = true;
		this.isSettingsPage = true;
		await renderComponent();
		const configs = ServicebotSettingsPage.featureList.configs;
		const virtualAgentConfig = configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.subConfig.isVisible, 'should render toggle');
	});

	test('it should render toggle state for submodule', async function(assert) {
		this.feature = 'collaborate';
		this.isSettingsPage = true;
		await renderComponent();
		const configs = ServicebotSettingsPage.featureList.configs;
		const virtualAgentConfig = configs.findOneBy('name', 'collaborate-config-card');
		assert.ok(virtualAgentConfig.subConfig.toggleBtn.isVisible, 'should render toggle');
		assert.ok(virtualAgentConfig.subConfig.toggleBtn.isToggledOn, 'should render toggled on state');
	});

	test('it should change the toggle state for submodule', async function(assert) {
		this.feature = 'collaborate';
		this.isSettingsPage = true;
		await renderComponent();
		const configs = ServicebotSettingsPage.featureList.configs;
		const virtualAgentConfig = configs.findOneBy('name', 'collaborate-config-card');
		assert.ok(virtualAgentConfig.subConfig.toggleBtn.isToggledOn, 'should render toggled on state');

		await virtualAgentConfig.subConfig.toggleBtn.click();
		assert.notOk(virtualAgentConfig.subConfig.toggleBtn.isToggledOn, 'should change the toggle state');
	});

	test('it should render plan based component with plan tag', async function(assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		stubCurrentAccount(GROWTH_PLAN);
		await renderComponent();

		const configs = ServicebotSettingsPage.featureList.configs;
		const virtualAgentConfig = configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.planTag.isVisible, 'should render plan tag');
		
	});

	test('it shows inline message and no tooltip when ai_agent_deployed is true', async function (assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model.ai_agent_deployed = true;
		this.model.virtual_agent_with_esm = true;

		await renderComponent();

		const virtualAgentConfig = ServicebotSettingsPage.featureList.configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.toggleBtn.isDisabled, 'toggle is disabled when ai_agent_deployed is true');

		virtualAgentConfig.toggleBtn.hover();
		await settled();

		assert.notOk(
			document.querySelector('[data-tippy-root] .tippy-content'),
			'no tooltip when disabled due to ai_agent_deployed'
		);
		assert.ok(
			document.querySelector('.servicebot-ai-agent-studio-conflict'),
			'inline message is shown when ai_agent_deployed is true'
		);
		assert.strictEqual(
			document.querySelector('.servicebot-ai-agent-studio-conflict').textContent.trim(),
			this.intl.t('fs.msteams.toggle_ai_agent_studio_deployed_note')
		);
	});

	test('it shows slack inline message and no tooltip when ai_agent_deployed is true', async function (assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model = A(settingsPageData).findBy('name', 'slack');
		this.appType = SLACK_APP_TYPE;
		this.appConstants = SERVICEBOT_APP_CONSTANTS.slack(
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: { slack: SLACK_FEATURES_RENDER_ORDER },
				appScreenshots: { slack: SLACK_APP_SCREENSHOTS }
			}
		);
		this.APIMappings = this.appConstants.APIMappings;
		this.appConfig = CONFIG_DATA.slack(this.intl, this.currentAccount);
		this.model.ai_agent_deployed = true;
		this.model.virtual_agent_with_esm = true;

		await renderComponent();

		const virtualAgentConfig = ServicebotSettingsPage.featureList.configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.toggleBtn.isDisabled, 'toggle is disabled when ai_agent_deployed is true');

		virtualAgentConfig.toggleBtn.hover();
		await settled();

		assert.notOk(
			document.querySelector('[data-tippy-root] .tippy-content'),
			'no tooltip when disabled due to ai_agent_deployed'
		);
		assert.strictEqual(
			document.querySelector('.servicebot-ai-agent-studio-conflict').textContent.trim(),
			this.intl.t('fs.slack.toggle_ai_agent_studio_deployed_note')
		);
	});

	test('it shows gchat inline message and no tooltip when ai_agent_deployed is true', async function (assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model = A(settingsPageData).findBy('name', 'gchat');
		this.appType = GCHAT_APP_TYPE;
		this.appConstants = SERVICEBOT_APP_CONSTANTS.gchat(
			this.intl,
			this.currentAccount.subscription.subscription_plan,
			this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
			this.currentAccount,
			{
				appFeaturesRenderOrder: { gchat: GCHAT_FEATURES_RENDER_ORDER },
				appScreenshots: { gchat: GCHAT_APP_SCREENSHOTS }
			}
		);
		this.APIMappings = this.appConstants.APIMappings;
		this.appConfig = CONFIG_DATA.gchat(this.intl, this.currentAccount);
		this.model.ai_agent_deployed = true;
		this.model.virtual_agent_with_esm = true;

		await renderComponent();

		const virtualAgentConfig = ServicebotSettingsPage.featureList.configs.findOneBy('name', 'virtual_agent-config-card');
		assert.ok(virtualAgentConfig.toggleBtn.isDisabled, 'toggle is disabled when ai_agent_deployed is true');

		virtualAgentConfig.toggleBtn.hover();
		await settled();

		assert.notOk(
			document.querySelector('[data-tippy-root] .tippy-content'),
			'no tooltip when disabled due to ai_agent_deployed'
		);
		assert.strictEqual(
			document.querySelector('.servicebot-ai-agent-studio-conflict').textContent.trim(),
			this.intl.t('fs.gchat.toggle_ai_agent_studio_deployed_note')
		);
	});

	test('it should show the tooltip message for disabled toggle when msp account', async function(assert) {
		stubCurrentAccount(MSP_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.appConfig = CONFIG_DATA['msteams'](this.intl, this.currentAccount);

		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model.virtual_agent_with_esm = false;
		this.model.ai_agent_deployed = false;

		await renderComponent();

		const virtualAgentConfig = getVirtualAgentConfig();
		assert.ok(virtualAgentConfig.toggleBtn.isDisabled, 'toggle is disabled for MSP account without ESM VA');

		const toggleWrapper = document.querySelector(
			'[data-test-id="virtual_agent-config-card"] [data-test-id="config-state-toggle-wrapper"]'
		);
		await triggerEvent(toggleWrapper, 'mouseenter');

		const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(tooltipElement, 'tooltip is visible when disabled toggle is hovered');
		assert.strictEqual(
			tooltipElement.textContent.trim(),
			'Not available in MSP mode',
			'shows MSP tooltip message'
		);
	});

	test('it should show upgrade VA wrapper when toggle on the virtual agent toggle', async function(assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model.virtual_agent_with_esm = true;
		this.model.ai_agent_deployed = false;

		const vaConfig = this.model.feature_configs.find((config) => config.name === 'virtual_agent');
		setProperties(vaConfig.configs, {
			legacy_va_customer: true,
			ml_suggestions: false,
			opt_for_advance_va: false
		});

		await renderComponent();

		const virtualAgentConfig = getVirtualAgentConfig();
		assert.notOk(virtualAgentConfig.toggleBtn.isToggledOn, 'virtual agent toggle starts off');

		await virtualAgentConfig.toggleBtn.click();
		await settled();

		assert.ok(virtualAgentConfig.toggleBtn.isToggledOn, 'virtual agent toggle is on after update');
		assert.ok(FeatureUpgrade.upgradeCard.isVisible, 'upgrade VA wrapper is visible when VA is toggled on');
	});

	test('it should trigger call back function when toggle off the VA state', async function(assert) {
		this.feature = 'virtual_agent';
		this.isSettingsPage = true;
		this.model.virtual_agent_with_esm = true;
		this.model.ai_agent_deployed = false;
		this.onVAToggleChange = sinon.spy();

		const vaConfig = this.model.feature_configs.find((config) => config.name === 'virtual_agent');
		setProperties(vaConfig.configs, {
			legacy_va_customer: true,
			ml_suggestions: true,
			opt_for_advance_va: false
		});

		await renderComponent();

		const virtualAgentConfig = getVirtualAgentConfig();
		assert.ok(virtualAgentConfig.toggleBtn.isToggledOn, 'virtual agent toggle starts on');

		await virtualAgentConfig.toggleBtn.click();
		await settled();

		assert.notOk(virtualAgentConfig.toggleBtn.isToggledOn, 'virtual agent toggle is off after update');
		assert.ok(this.onVAToggleChange.calledOnceWith(false), 'onVAToggleChange is called when VA is toggled off');
	});

	test('It should render learn more in on-call-management feature', async function(assert) {
		await render(hbs` 
			<Admin::Servicebot::ConfigCard::LearnMore/>
		`)

		assert.ok(ServicebotSettingsPage.learnMore.isVisible, 'Should render learn more link in oncall management');
	});
});