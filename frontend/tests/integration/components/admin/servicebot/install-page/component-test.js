import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import commonUtils from 'freshservice/utils/common';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';
import MS_TEAMS from 'freshservice/constants/admin/servicebot/msteams';
import SlackServicebotPage from 'freshservice/tests/pages/components/admin/servicebot/slack';
import MsteamsServicebotPage from 'freshservice/tests/pages/components/admin/servicebot/msteams';
import SLACK from 'freshservice/constants/admin/servicebot/slack';
import settingsPageData from "freshservice/mirage/fixtures/service_bot/settings-page";
import { A } from "@ember/array";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { PLAN_NAME } from 'freshservice/constants/admin/servicebot/app_constants';

module('Integration | Component | admin/servicebot/install-page', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
    setupTranslations(hooks);

	function renderComponent(){
		return render(hbs`<Admin::Servicebot::InstallPage
			@title="msteams"
			@model={{this.model}}
			@appName={{this.appName}}
		/>`);
	}

	hooks.beforeEach(function(){
		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.model = A(settingsPageData).findBy('name', 'msteams');
		stubCurrentAccount({
			subscription: {subscription_plan: 'Enterprise'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: ['ms_teams_v2']
		});
		this.appName = 'msteams';
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
	})

	test('it should render msteams install page', async function(assert) {
		await renderComponent();
		assert.ok(ServicebotInstallPage.isVisible, 'should render servicebot install page');
	});

	test('it should invoke open url in Pro plan with THP not on', async function(assert){

		this.sinon.stub(commonUtils, 'openUrl');
		stubCurrentAccount({
			subscription: {subscription_plan: 'Pro'},
			virtualAgentEnabled: false, // THP off
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: ['ms_teams_v2']
		});
		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();
		assert.ok(
			commonUtils.openUrl.calledWith(`${MS_TEAMS.TEAMS_AUTH_URL}?features=${encodeURIComponent('collaborate')}`),
			'it should invoke open url without VA'
		);

		stubCurrentAccount({
			subscription: {subscription_plan: 'Pro'},
			virtualAgentEnabled: true, // THP off
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: ['ms_teams_v2']
		});
		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();
		assert.notOk(
			commonUtils.openUrl.calledWith(`${MS_TEAMS.TEAMS_AUTH_URL}?features=${encodeURIComponent('collaborate,virtual_agent')}`),
			'it should invoke open url with VA'
		);
	});

	test('it should generate auth url and load it in current page', async function(assert){
		this.sinon.stub(commonUtils, 'openUrl');
		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();
		assert.ok(commonUtils.openUrl.calledOnceWith(`${MS_TEAMS.TEAMS_AUTH_URL}?features=${encodeURIComponent('collaborate,virtual_agent')}`), 'it should invoke open url with generated url');
	});

	test('it should directly call auth url with query params when clicks the install button in testing mode', async function(assert){
		this.sinon.stub(commonUtils, 'openUrl');
		stubCurrentAccount({
			subscription: {subscription_plan: 'Enterprise'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: ['ms_teams_v2']
		});
		const apiData = this.model.feature_configs.find(
			(config) => config.name === 'virtual_agent'
		);
		apiData.configs.testing_mode = true;

		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();
		assert.ok(commonUtils.openUrl.calledOnceWith(`${MS_TEAMS.TEAMS_AUTH_URL}?features=${encodeURIComponent('collaborate,virtual_agent')}`), 'it should invoke open url with generated url');
	});

	test('it should call nativeFormSubmit when app install button is clicked and temp feature is not present', async function(assert) {
		stubCurrentAccount({
			subscription: {subscription_plan: 'Enterprise'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: []
		});
		this.sinon.stub(commonUtils, 'nativeFormSubmit'); // Stub nativeFormSubmit
		const csrfToken = 'test_csrf_token';
		this.sinon.stub(this.currentAccount, 'getCsrfToken').returns(csrfToken); // Stub getCsrfToken

		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();

		assert.ok(
			commonUtils.nativeFormSubmit.calledOnce,
			'nativeFormSubmit should be called once'
		);
	});

	test('it should include create_channel param in auth url, when slack multi workspace is enabled', async function(assert){
		this.sinon.stub(commonUtils, 'openUrl');
		stubCurrentAccount({
			subscription: {subscription_plan: 'Enterprise'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: ['ms_teams_v2']
		});

		this.appName = 'slack';
		await renderComponent();
		await ServicebotInstallPage.appInstallBtn.click();
		assert.ok(commonUtils.openUrl.calledOnceWith(`${SLACK.SLACK_AUTH_URL}?features=${encodeURIComponent('collaborate,virtual_agent')}&create_channel=true`), 'it should invoke open url with generated url');
	});

	test('MSP_ENV: it should render the msp version of how to install slack page', async function(assert) {
		stubCurrentAccount({
			subscription: {subscription_plan: 'Core'},
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: []
		});
		this.appName = 'slack';
		this.model = A(settingsPageData).findBy('name', 'slack');
		await render(hbs`<Admin::Servicebot::InstallPage
			@title="slack"
			@model={{this.model}}
			@appName={{this.appName}}
		/>`)
		assert.ok(ServicebotInstallPage.isVisible, 'should render servicebot install page');
		assert.ok(SlackServicebotPage.installPage.isHowToInstallTabVisible, 'shows the how to install tab');

		await SlackServicebotPage.installPage.clickHowToInstallTab();
		assert.equal(SlackServicebotPage.installPage.installSteps, this.intl.t('fs.slack.how_to_install_content', {
			virtualAgent: this.intl.t('fs.servicebot.virtual_agent')
		}), 'shows the install steps');
	});

	test('MSP_ENV: it should render the msp version of how to install MsTeams page', async function(assert) {
		stubCurrentAccount({
			subscription: {subscription_plan: PLAN_NAME.Core },
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 8,
			temp_features: []
		});
		this.model = A(settingsPageData).findBy('name', 'msteams');
		await render(hbs`<Admin::Servicebot::InstallPage
			@title="MsTeams"
			@model={{this.model}}
			@appName="msteams"
		/>`)
		assert.ok(ServicebotInstallPage.isVisible, 'should render servicebot install page');
		await MsteamsServicebotPage.installPage.clickHowToInstallTab();
		assert.ok(MsteamsServicebotPage.installPage.isHowToInstallTabVisible, 'shows the how to install content');
	});


	test('ESM_ENV: it should render the msp version of how to install slack page', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({
			subscription: {subscription_plan: 'BusinessTeamPro'},
			isMultiWorkspaceMode: true,
			isEsmCloudType: true,
			currentWorkspaceId: 8,
			temp_features: []
		});
		this.appName = 'slack';
		this.model = A(settingsPageData).findBy('name', 'slack');
		await render(hbs`<Admin::Servicebot::InstallPage
			@title="slack"
			@model={{this.model}}
			@appName={{this.appName}}
		/>`)
		assert.ok(ServicebotInstallPage.isVisible, 'should render servicebot install page');
		assert.ok(SlackServicebotPage.installPage.isHowToInstallTabVisible, 'shows the how to install tab');

		await SlackServicebotPage.installPage.clickHowToInstallTab();
		assert.equal(SlackServicebotPage.installPage.installSteps, this.intl.t('fs.slack.how_to_install_content', {
			virtualAgent: this.intl.t('fs.servicebot.virtual_agent')
		}), 'shows the install steps');
	});


	test('ESM_ENV: it should render the esm version of how to install MsTeams page', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({
			subscription: {subscription_plan: 'BusinessTeamPro' },
			isMultiWorkspaceMode: true,
			isEsmCloudType: true,
			currentWorkspaceId: 8,
			temp_features: []
		});
		this.model = A(settingsPageData).findBy('name', 'msteams');
		await render(hbs`<Admin::Servicebot::InstallPage
			@title="MsTeams"
			@model={{this.model}}
			@appName="msteams"
		/>`)
		assert.ok(ServicebotInstallPage.isVisible, 'should render servicebot install page');
		await MsteamsServicebotPage.installPage.clickHowToInstallTab();
		assert.ok(MsteamsServicebotPage.installPage.isHowToInstallTabVisible, 'shows the how to install content');
	});
});
