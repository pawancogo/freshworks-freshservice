import { module, test } from 'qunit';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ConfigsPage from 'freshservice/tests/pages/components/admin/freddy-configs';
import { STATIC_CONFIGS, NAME_FEATURE_MAP } from 'freshservice/constants/admin/freddy-configs';
import { FREDDY_CONFIGS } from 'freshservice/constants/admin/freddy-configs';
import Response from "ember-cli-mirage/response";
import sinon from "sinon";

const STUB_ACCOUNT = {
	overrideAccountAttribute: ()=>{/*do nothing*/},
	accountData: {'freddy_configs': {'va_summarize_enabled': true}},
	temp_features: ['servicebot_chatgpt'],
	installedApps:{
		msteams: true
	},
	features: ["virtual_agent"]
};

module('Integration | Component | admin/freddy-configs/configs/state', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function(){
		stubCurrentAccount(STUB_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.freddyConfigsData = this.owner.lookup('service:freddy-configs-data');
		this.freddyConfigsData.apiData = {};

		this.set('configName', 'va_summarize');
		this.set('disabled', false);

		this.staticConfig = "dummy_static_config";
		this.staticConfigAccountAttr = "dummy_static_config_enabled";
		STATIC_CONFIGS.push(this.staticConfig);
		NAME_FEATURE_MAP[this.staticConfig] = {
			accountAttrName: this.staticConfigAccountAttr
		}
	})

	test('it renders', async function(assert) {
		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.ok(ConfigsPage.configState.isVisible, 'it should render config state');
		assert.ok(ConfigsPage.configState.isToggleVisible, 'it should render toggle button');
		assert.ok(ConfigsPage.configState.isToggledOn, 'it should be toggled on state');
	});

	test('it displays toggled off state if accountAttr is false and temp-feature is enabled', async function(assert) {
		this.currentAccount.accountData = {'freddy_configs': {}}; //Resetting accountData
		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleVisible, 'it should render toggle button');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should be toggled off state');
	});

	test('it displays "deactivated" state if feature flag is not enabled', async function(assert) {
		this.set('configName', 'va_summarize');
		this.currentAccount.accountData = {'freddy_configs': {'va_summarize_enabled': false}};
		this.currentAccount.temp_features = [];

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.ok(isDeactivated, 'it should render deactivated state');
	});

	test('it displays "deactivated" state if args.deactivated is true', async function(assert) {

		this.set('disabled', true);

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);
		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.ok(isDeactivated, 'it should render deactivated state');
	});

	test('it displays "deactivated" state when AI Agent Studio is deployed on slack and msteams', async function(assert) {
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: true, msteams: true, gchat: false, support_portal: false }
		};
		this.currentAccount.installedApps.service_bot_slack = true;
		this.currentAccount.installedApps.msteams = true;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn;

		assert.ok(isDeactivated, 'va_summarize toggle is deactivated when slack and msteams have AI Agent Studio deployments');
	});

	test('it displays "Enabled" state', async function(assert) {
		this.set('configName', this.staticConfig);
		this.currentAccount.accountData.freddy_configs[this.staticConfigAccountAttr] = true;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);
		assert.ok(ConfigsPage.configState.isStaticEnabledStateVisible, 'it should render "Enabled" state');
	});

	test('it displays "deactivated" state for static config if deactivated', async function(assert) {
		this.set('configName', this.staticConfig);
		this.set('disabled', true);
		this.currentAccount.accountData.freddy_configs[this.staticConfigAccountAttr] = true;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.ok(isDeactivated, 'it should render deactivated state');
	});

	test('it displays "deactivated" state if static config is not enabled', async function(assert) {
		this.set('configName', this.staticConfig);
		this.currentAccount.accountData.freddy_configs[this.staticConfigAccountAttr] = false;

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isStaticEnabledStateVisible, 'it should not render "Enabled" state');

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.ok(isDeactivated, 'it should render deactivated state');
	});

	test('it updates state', async function(assert) {

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let currentState = ConfigsPage.configState.isToggledOn;

		await ConfigsPage.configState.clickToggleButton();

		let newState = ConfigsPage.configState.isToggledOn;

		assert.notEqual(currentState, newState, 'it should update state');
	});

	test('it should show toggled on state if virtual_agent_portal is enabled', async function(assert) {
		this.set('configName', 'virtual_agent_portal');
		this.currentAccount.accountData = {'freddy_configs': {'virtual_agent_portal_enabled': true}};
		this.currentAccount.temp_features = ['mee_virtual_agent_portal'];

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.ok(ConfigsPage.configState.isToggledOn, 'it should be toggled on');
	});

	test('it should show toggled off state if virtual_agent_portal is disabled', async function(assert) {
		this.set('configName', 'virtual_agent_portal');
		this.currentAccount.accountData = {'freddy_configs': {'virtual_agent_portal_enabled': false}};
		this.currentAccount.temp_features = ['mee_virtual_agent_portal'];

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.notOk(ConfigsPage.configState.isToggleDisabled, 'it should not disable toggle');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should be toggled off');
	});

	test('it displays deactivated state when AI Agent Studio is deployed on support portal', async function(assert) {
		this.set('configName', 'virtual_agent_portal');
		this.freddyConfigsData.apiData = {
			ai_agent_deployed_channels: { slack: false, msteams: false, gchat: false, support_portal: true }
		};
		this.currentAccount.accountData = { freddy_configs: { virtual_agent_portal_enabled: true } };
		this.set('configOptions', {
			hintMessage: 'Enable Freddy AI Agent on support portal',
			showHintOnToggleOff: true
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
			@configOptions={{this.configOptions}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleDisabled, 'support portal toggle is disabled when AI Agent Studio is deployed');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'support portal toggle is off when deactivated');

		await ConfigsPage.configState.hoverConfigState();
		await settled();

		assert.notOk(
			document.querySelector('[data-tippy-root] .tippy-content'),
			'no tooltip when disabled due to AI Agent Studio on support portal'
		);
	});

	test('it should update state when toggled for virtual_agent_portal', async function(assert) {

		this.set('configName', 'virtual_agent_portal');
		this.currentAccount.accountData = {'freddy_configs': {'virtual_agent_portal_enabled': false}};
		this.currentAccount.temp_features = ['mee_virtual_agent_portal'];

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let currentState = ConfigsPage.configState.isToggledOn;
		await ConfigsPage.configState.clickToggleButton();
		let newState = ConfigsPage.configState.isToggledOn;
		assert.notEqual(currentState, newState, 'it should update state');
	});

	test('it should show something went wrong on invalid value and should not update toggle state', async function(assert) {
		this.set('configName', 'test'); //Should throw error on passing a wrong config name

		//setting undefined to mimick error scenario as accountAttr/temp_feature will be undefined for config named 'test'
		this.currentAccount.accountData = {'freddy_configs': {undefined: true}};
		this.currentAccount.hasTempFeature = ()=>true;

		const dangerFlash = spyFlashMessage('danger');

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let currentState = ConfigsPage.configState.isToggledOn;

		await ConfigsPage.configState.clickToggleButton();

		let newState = ConfigsPage.configState.isToggledOn;

		assert.equal(currentState, newState, 'it should not update toggle state');

		assert.ok(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'it should display "something went wrong" toast message');
	});

	test('it should show Freddy insights experience is enabled messaga when the toggle is enabled', async function(assert) {
		const successFlash = spyFlashMessage('success');

		this.set('configName', 'freddy_insights');
		stubCurrentAccount({
			features: [ 'freddy_config'],
			accountData: {'freddy_configs': {'freddy_insights_enabled': false }},
			temp_features: ['freddy_insights'],
			overrideAccountAttribute: () => {},
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		const currentState = ConfigsPage.configState.isToggledOn;
		await ConfigsPage.configState.clickToggleButton();

		const newState = ConfigsPage.configState.isToggledOn;

		assert.notEqual(currentState, newState, 'it should update the toggle state');

		assert.ok(successFlash.calledWith(this.intl.t('fs.alert_intelligence.freddy_status.enable_freddy_insights')), 'it should display "Freddy insights experience is enabled" message');
	});

	test('it should show Kbase topic recommendation info message when kbase_insights toggle is enabled', async function(assert) {
		const successFlash = spyFlashMessage('success');
		this.server.put('/api/_/freddy-configs', () => {
			return new Response(200, {}, {});
		});

		this.set('configName', 'kbase_insights');
		stubCurrentAccount({
			features: [ 'freddy_config' ],
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: false 
				},
				kbase_insights_temp_flag_enabled: true
			},
			overrideAccountAttribute: () => {},
			hasTempFeature: () => true,
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::State
				@configName={{this.configName}}
				@disabled={{this.disabled}}
			/>
		`);

		const currentState = ConfigsPage.configState.isToggledOn;
		await ConfigsPage.configState.clickToggleButton();

		const newState = ConfigsPage.configState.isToggledOn;

		assert.notEqual(currentState, newState, 'it should update the toggle state');
		assert.ok(successFlash.calledWith(this.intl.t('freddy_configs.kbase_topic_recomendationInfo')), 'it should display "Kbase topic recommendation info" message');
	});

	test('it should should check accountAttr feature flag and show toggled off state', async function(assert) {

		this.set('configName', 'similar_incident_suggester');
		stubCurrentAccount({
			accountData: { 'similar_incident_suggester': true, 'freddy_configs':{'similar_incident_suggester_enabled': false }},
			overrideAccountAttribute: () => {},
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		assert.ok(ConfigsPage.configState.isToggleVisible, 'it should render toggle button');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should show toggled off state');
	});

	test('it should should show toggle if feature flag is not available', async function(assert) {

		this.set('configName', 'similar_incident_suggester');
		stubCurrentAccount({
			accountData: {'freddy_configs': {'similar_incident_suggester_enabled': false }},
			overrideAccountAttribute: () => {},
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.notOk(isDeactivated, 'it should not render deactivated state');
		assert.notOk(ConfigsPage.configState.isToggledOn, 'it should show toggled off state');
	});

	test('it should should check accountAttr feature flag and show deactivated', async function(assert) {

		this.set('configName', 'ticket_field_suggester');
		this.set('disabled', true);
		stubCurrentAccount({
			accountData: {'freddy_configs':{ 'ticket_field_suggester_feature': false}, 'is_tfs_enabled': false },
			overrideAccountAttribute: () => {},
		});

		await render(hbs`
		<Admin::FreddyConfigs::Configs::State
			@configName={{this.configName}}
			@disabled={{this.disabled}}
		/>`);

		let isDeactivated = ConfigsPage.configState.isToggleDisabled && !ConfigsPage.configState.isToggledOn

		assert.ok(isDeactivated, 'it should render deactivated state');
	});

	test('it should trigger tfsToggleEvent when toggled if TFS v2 flag is true', async function(assert) {
		assert.expect(3);

		const toggleEventSpy = sinon.spy();
		document.addEventListener('tfsToggleEvent', toggleEventSpy);

		this.set('configName', 'ticket_field_suggester');
		this.server.put('/api/_/freddy-configs', () => {
			return new Response(200, {}, {});
		});
		this.staticConfig = "ticket_field_suggester";
		this.staticConfigAccountAttr = "is_tfs_enabled";
		NAME_FEATURE_MAP[this.staticConfig] = {
			accountAttrName: this.staticConfigAccountAttr
		}

		stubCurrentAccount({
			accountData: { freddy_configs: { is_tfs_enabled: false, ticket_field_suggester_feature: true }, temp_features: { mee_tfs_custom_fields: true, mee_tfs_v2_erm: true, mee_tfs_v2_ui_erm: true } },
			overrideAccountAttribute: () => {},
			hasTempFeature: () => true,
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::State
				@configName={{this.configName}}
				@disabled={{this.disabled}}
			/>
		`);

		assert.notOk(ConfigsPage.configState.isToggledOn, 'The toggle is initially off');

		await ConfigsPage.configState.clickToggleButton();

		assert.ok(ConfigsPage.configState.isToggledOn, 'The toggle is now on');
		assert.ok(toggleEventSpy.calledOnce, 'tfsToggleEvent was triggered');

		document.removeEventListener('tfsToggleEvent', toggleEventSpy);
		delete NAME_FEATURE_MAP[this.staticConfig];
	});

	test('shows tooltip on hover when toggle is ON and hint conditions are satisfied', async function(assert) {
		this.set('configName', 'kbase_insights');
		this.set('disabled', false);

		stubCurrentAccount({
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: false
				}
			},
			overrideAccountAttribute: () => {},
			hasTempFeature: () => true,
			isKbaseEnabled: true,
			isFreddyCopilotEnabled: true,
			skipFreddyAddonCheck: true,
			hasFreddyConfig: () => true,
			hasKbaseInsightsConfig: false,
			kbaseInsightsTempFlagEnabled: true,
			hasFeature: () => true,
			subscription: { subscription_plan: 'Enterprise' }
		});
		
		this.set('freddyConfigs', FREDDY_CONFIGS(this.intl, this.currentAccount));
		const copilotConfig = this.freddyConfigs.find(config => config.name === 'copilot');
		const kbaseInsightsConfig = copilotConfig.subConfigs.find(subConfig => subConfig.name === 'kbase_insights');
		const hintMessage = kbaseInsightsConfig.configOptions.hintMessage;
		this.set('configOptions', {
			hintMessage: hintMessage,
			showHintOnToggleOff: true,
			showHintWhenEnabled: true,
			showHintWhenToggleOffState: false
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::State
				@configName={{this.configName}}
				@disabled={{this.disabled}}
				@configOptions={{this.configOptions}}
			/>
		`);

		assert.notOk(ConfigsPage.configState.isToggledOn, 'Toggle is OFF');		
	});

	test('it should call updateModalConfig when provided and toggle is successful', async function(assert) {
		assert.expect(3);

		const updateModalConfigSpy = sinon.spy();
		this.set('updateModalConfig', updateModalConfigSpy);

		this.server.put('/api/_/freddy-configs', () => {
			return new Response(200, {}, {});
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::State
				@configName={{this.configName}}
				@disabled={{this.disabled}}
				@updateModalConfig={{this.updateModalConfig}}
			/>
		`);

		const currentState = ConfigsPage.configState.isToggledOn;
		await ConfigsPage.configState.clickToggleButton();
		const newState = ConfigsPage.configState.isToggledOn;

		assert.notEqual(currentState, newState, 'it should update toggle state');
		assert.ok(updateModalConfigSpy.calledOnce, 'updateModalConfig should be called once');
		assert.ok(updateModalConfigSpy.calledWith(newState), 'updateModalConfig should be called with the new state');
	});

	test('it should work normally when updateModalConfig is not provided', async function(assert) {
		this.server.put('/api/_/freddy-configs', () => {
			return new Response(200, {}, {});
		});

		await render(hbs`
			<Admin::FreddyConfigs::Configs::State
				@configName={{this.configName}}
				@disabled={{this.disabled}}
			/>
		`);

		const currentState = ConfigsPage.configState.isToggledOn;
		await ConfigsPage.configState.clickToggleButton();
		const newState = ConfigsPage.configState.isToggledOn;

		assert.notEqual(currentState, newState, 'it should update toggle state even without updateModalConfig');
	});

	module('STS similar incident suggester (onToggle early return, component.js 88-92)', function (innerHooks) {
		innerHooks.afterEach(function () {
			this.owner.lookup('service:freddy-configs-data').setApiData({});
		});

		test('it shows STS disable popup and skips freddy-config PUT when shouldShowStsProcessingBadge is true', async function (assert) {
			let putRequestCount = 0;
			this.server.put('/api/_/freddy-configs', () => {
				putRequestCount += 1;
				return new Response(200, {}, {});
			});

			this.set('configName', 'similar_incident_suggester');
			stubCurrentAccount({
				isFreddyCopilotEnabled: true,
				geo_limitation_consent_enabled: true,
				accountData: { freddy_configs: { similar_incident_suggester_enabled: true } },
				overrideAccountAttribute: () => {},
				temp_features: A(['ai_copilot_sts_geo_slider']),
			});
			this.currentAccount = this.owner.lookup('service:current-account');
			this.owner.lookup('service:freddy-configs-data').setApiData({
				sts_onboarded: false,
				similar_incident_suggester: true,
			});

			await render(hbs`
				<Admin::FreddyConfigs::Configs::State
					@configName={{this.configName}}
					@disabled={{this.disabled}}
				/>
			`);

			await ConfigsPage.configState.clickToggleButton();

			assert.equal(putRequestCount, 0, 'early return: no updateConfig / PUT until the popup flow');
			assert.dom('#copilot-disable-popup').exists('STS disable popup is rendered');
		});

		test('it does not open the popup and persists toggle off when shouldShowStsProcessingBadge is false', async function (assert) {
			this.server.put('/api/_/freddy-configs', () => {
				return new Response(200, {}, {});
			});
			this.set('configName', 'similar_incident_suggester');
			stubCurrentAccount({
				isFreddyCopilotEnabled: true,
				accountData: { freddy_configs: { similar_incident_suggester_enabled: true } },
				overrideAccountAttribute: () => {},
			});
			this.currentAccount = this.owner.lookup('service:current-account');
			this.owner.lookup('service:freddy-configs-data').setApiData({
				sts_onboarded: true,
				similar_incident_suggester: true,
			});

			await render(hbs`
				<Admin::FreddyConfigs::Configs::State
					@configName={{this.configName}}
					@disabled={{this.disabled}}
				/>
			`);

			await ConfigsPage.configState.clickToggleButton();

			assert.dom('#copilot-disable-popup').doesNotExist();
			assert.notOk(ConfigsPage.configState.isToggledOn, 'normal path: toggle turns off and API runs');
		});

		test('it shows enable STS success toast when similar incident suggester is enabled via PUT and ai_copilot_sts_geo_slider temp feature is on', async function (assert) {
			this.server.put('/api/_/freddy-configs', () => {
				return new Response(200, {}, {});
			});

			const successFlash = spyFlashMessage('success');
			this.set('configName', 'similar_incident_suggester');
			stubCurrentAccount({
				isFreddyCopilotEnabled: true,
				geo_limitation_consent_enabled: true,
				accountData: { freddy_configs: { similar_incident_suggester_enabled: false } },
				overrideAccountAttribute: () => {},
				temp_features: A(['ai_copilot_sts_geo_slider']),
			});
			this.currentAccount = this.owner.lookup('service:current-account');
			this.owner.lookup('service:freddy-configs-data').setApiData({
				sts_onboarded: true,
				similar_incident_suggester: true,
			});

			await render(hbs`
				<Admin::FreddyConfigs::Configs::State
					@configName={{this.configName}}
					@disabled={{this.disabled}}
				/>
			`);

			assert.notOk(ConfigsPage.configState.isToggledOn, 'STS toggle starts off');
			await ConfigsPage.configState.clickToggleButton();
			assert.ok(ConfigsPage.configState.isToggledOn, 'STS toggle is on after successful PUT');

			assert.ok(
				successFlash.calledWith(this.intl.t('freddy_configs.similar_ticket_suggester_banner.enable_sts')),
				'shows enable_sts success toast when geo slider temp feature is enabled'
			);
		});
	});



});
