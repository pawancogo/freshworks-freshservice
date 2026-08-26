import { A } from '@ember/array';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { SERVICEBOT_APP_CONSTANTS } from 'freshservice/constants/admin/servicebot/app_constants';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	getSinonContext,
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import FeatureUpgrade from 'freshservice/tests/pages/components/admin/servicebot/feature-upgrade';
import AddChannelsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/add-channels';
import NotificationsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/notifications-modal';
import ServicebotSettingsPage from 'freshservice/tests/pages/components/admin/servicebot/settings-page';
import DeleteConfirmationModal from 'freshservice/tests/pages/components/admin/servicebot/settings/delete-confirmation-modal';
import StepperPage from 'freshservice/tests/pages/components/admin/servicebot/settings/stepper';
import MultiWorkspace from 'freshservice/tests/pages/components/admin/servicebot/settings/workspaces/workspace-accordion';
import commonUtils from 'freshservice/utils/common';
import { module, test } from 'qunit';
import MSPClient3 from 'freshservice/mirage/fixtures/clients/mspClient3';
import { APP_TYPE as MS_TEAMS_APP_TYPE } from 'freshservice/constants/admin/servicebot/msteams';
import { APP_TYPE as SLACK_APP_TYPE } from 'freshservice/constants/admin/servicebot/slack';

function renderComponent() {
	return render(hbs`
		<Admin::Servicebot::SettingsPage
			@appName={{this.appName}}
			@title={{t 'fs.msteams.servicebot_for_msteams'}}
			@model={{this.model}}
			@isFromInstallPage={{this.isSetup}}
			@installedWorkspaceId={{this.installedWorkspaceId}}
			@resetSetupParams={{this.resetSetupParams}}
		/>
	`);
}

function testsInsideWorkspaces({ isInsideWorkspace }) {
	const appName = isInsideWorkspace ? 'slack' : 'msteams';
	const appNameAlternate = isInsideWorkspace ? 'slack' : 'ms_teams';

	test('it renders setting page', async function (assert) {
		this.model.auth_required = false;
		await renderComponent();

		assert.equal(
			ServicebotSettingsPage.header.appName,
			this.intl.t('fs.servicebot.title', {
				appName: this.intl.t(`fs.common.${appNameAlternate}`)
			})
		);
		assert.equal(
			ServicebotSettingsPage.header.appDescription,
			this.intl.t(`fs.${appName}.app_description`)
		);

		//Setting button should not be visible on slack multi workspace
		const isSettingsButtonVisible =
			ServicebotSettingsPage.header.settingsBtn.isVisible;
		assert.equal(
			isSettingsButtonVisible,
			!isInsideWorkspace,
			`Should ${!isInsideWorkspace ? '' : 'not '}render settings button`
		);

		assert.ok(
			ServicebotSettingsPage.featureList.isVisible,
			'Should render features list'
		);

		assert.ok(
			ServicebotSettingsPage.header.deleteBtn.isVisible,
			'Should render delete button'
		);

		assert.notOk(
			ServicebotSettingsPage.header.authorizeBanner.isVisible,
			'should not show the reauth banner without auth_required'
		);
	});

	test('It should show the featured config first and then available config with start plan tag', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Growth'
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		await renderComponent();

		const configs = ServicebotSettingsPage.featureList.configs;
		const collabConfig = configs.filterBy('name', 'collaborate-config-card')[0];
		const VAConfig = configs.filterBy('name', 'virtual_agent-config-card')[0];

		assert.equal(
			VAConfig.description.text,
			`t:fs.${appName}.features.virtual_agent_desc:()`,
			'Should render virtual agent description translation key correctly'
		);

		assert.ok(
			collabConfig.toggleBtn.isVisible,
			'Features config is visible with toggle state'
		);
		assert.ok(
			VAConfig.planTag.isVisible,
			'Available config is visible with toggle state'
		);
	});

	test('Should show VA toggle, in non enterprise plan, with THP on', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Pro'
			},
			virtualAgentEnabled: true,
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});

		await renderComponent();

		let configs = ServicebotSettingsPage.featureList.configs;
		let VAConfig = configs.filterBy('name', 'virtual_agent-config-card')[0];

		assert.ok(
			VAConfig.toggleBtn.isVisible,
			'VA available and ON in Pro plan, with THP on'
		);
	});

	test('Should show disabled VA toggle, in all plans, if MSP without esm', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Starter'
			},
			virtualAgentEnabled: true,
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			features: ['msp_plugin']
		});

		await renderComponent();

		let configs = ServicebotSettingsPage.featureList.configs;
		let VAConfig = configs.filterBy('name', 'virtual_agent-config-card')[0];

		assert.ok(
			VAConfig.toggleBtn.isDisabled,
			'VA is shown, as disabled message for MSP accounts'
		);
	});

	test('it should show something went wrong on invalid value and should not update toggle state', async function (assert) {
		this.set('configName', 'test'); //Should throw error on passing a wrong config name
		const MOCK_ERRORS = {
			SERVER_ERROR: { status: '500' }
		};

		let apiUrl = '/api/_/slack';

		if (!isInsideWorkspace) {
			this.appName = 'msteams';
			apiUrl = '/api/_/collaboration-config';
		}

		this.server.put(
			apiUrl,
			{ errors: [MOCK_ERRORS.SERVER_ERROR] },
			500
		);

		const dangerFlash = spyFlashMessage('danger');

		await renderComponent();

		const configs = ServicebotSettingsPage.featureList.configs;
		const collabConfig = configs.filterBy('name', 'collaborate-config-card')[0];

		await collabConfig.toggleBtn.click();

		assert.ok(
			dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'it should display "something went wrong" toast message'
		);
	});

	test('Should show surveys when uninstall popup for slack appears', async function (assert) {
		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Growth'
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['csat_survey_serv']
		});

		await renderComponent();
		await ServicebotSettingsPage.header.deleteBtn.click();

		assert
			.dom(document.querySelector('.ember-modal-body'))
			.hasTextContaining('surveys', 'Survey Name exists');
		assert.ok(
			ServicebotSettingsPage.header.deleteConfirmationPopup.isVisible,
			'should render notifications modal initially'
		);
	});

	test('It should set the optforAdvanceVA value to false when toggle off the VA feature', async function (assert) {
		this.model.auth_required = true;
		this.sinon.stub(commonUtils, 'openUrl');
		this.feature = 'virtual_agent';

		if (!isInsideWorkspace) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				temp_features: ['mee_legacy_va_migrate']
			});
			this.model.feature_configs[0].configs = {
				legacy_va_customer: true,
				ml_suggestions: true,
				opt_for_advance_va: true
			};
		} else {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				temp_features: ['mee_legacy_va_migrate', 'esm']
			});

			this.model.workspaces[0].feature_configs[0].configs = {
				legacy_va_customer: true,
				ml_suggestions: true,
				opt_for_advance_va: true,
				virtual_agent: true
			};
		}

		await renderComponent();

		const configs = ServicebotSettingsPage.featureList.configs;
		let VAConfig;
		if (!isInsideWorkspace) {
			VAConfig = configs.findOneBy('name', 'virtual_agent-config-card');
		} else {
			VAConfig = configs.objectAt(0);
		}

		assert.ok(VAConfig.toggleBtn.isToggledOn, 'should render toggled on state');
		assert.ok(
			VAConfig.downgradeCard.isVisible,
			'Should show downgrade Advance VA container'
		);

		//Disabling off the VA feature
		await VAConfig.toggleBtn.click();

		//Again enabling the state of the VA feature
		await VAConfig.toggleBtn.click();
		assert.ok(
			VAConfig.upgradeCard.isVisible,
			'Shoule show Upgrade Advance VA container after disable VA feature'
		);
	});

	test('Should open the add channels modal from the advanced VA upgarde success popup', async function (assert) {
		this.model.auth_required = true;
		this.appName = appName;
		this.feature = 'virtual_agent';

		stubCurrentAccount({
			subscription: {
				subscription_plan: 'Enterprise'
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			temp_features: ['mee_legacy_va_migrate', 'esm']
		});

		if (!isInsideWorkspace) {
			this.apiData = this.model.feature_configs.find(
				(config) => config.name === 'virtual_agent'
			).configs;
		} else {
			this.apiData = this.model.workspaces[0].feature_configs.find(
				(config) => config.name === 'virtual_agent'
			).configs;
		}

		setProperties(this.apiData, {
			legacy_va_customer: true,
			ml_suggestions: true,
			opt_for_advance_va: false,
			whitelisted_groups: []
		});

		await renderComponent();

		const configs = ServicebotSettingsPage.featureList.configs;
		let VAConfig;
		if (!isInsideWorkspace) {
			VAConfig = configs.findOneBy('name', 'virtual_agent-config-card');
		} else {
			VAConfig = configs.objectAt(0);
		}

		assert.ok(
			VAConfig.upgradeCard.isVisible,
			'Shoule show Upgrade Advance VA container'
		);

		await VAConfig.upgradeButton.click();

		assert.ok(
			VAConfig.vaUpgradeSuccessModal.isVisible,
			'Upgrade Success modal is visible'
		);
		assert.ok(
			FeatureUpgrade.sumbitButton.isVisible,
			'Add channels action is visible'
		);

		await FeatureUpgrade.sumbitButton.click();
		assert.ok(AddChannelsModal.isVisible, 'Add channels modal is opened');
	});

	test('MSP_ENV: it renders setting page for MSP client in MSP', async function (assert) {
		this.model.auth_required = false;
		await renderComponent();

		assert.equal(
			ServicebotSettingsPage.header.appName,
			this.intl.t('fs.servicebot.title', {
				appName: this.intl.t(`fs.common.${appNameAlternate}`)
			})
		);
		assert.equal(
			ServicebotSettingsPage.header.appDescription,
			this.intl.t(`fs.${appName}.app_description`)
		);

		//Setting button should not be visible on slack multi workspace
		const isSettingsButtonVisible =
			ServicebotSettingsPage.header.settingsBtn.isVisible;
		assert.equal(
			isSettingsButtonVisible,
			!isInsideWorkspace,
			`Should ${!isInsideWorkspace ? '' : 'not '}render settings button`
		);

		assert.ok(
			ServicebotSettingsPage.featureList.isVisible,
			'Should render features list'
		);
	});
}

module(
	'Integration | Component | admin/servicebot/settings-page',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			this.model = A(settingsPageData).findBy('name', 'msteams');
			this.appName = 'msteams';

			this.sinon = getSinonContext();
			this.isSetup = false;
			this.resetSetupParams = () => {};
		});

		testsInsideWorkspaces({ isInsideWorkspace: false });

		test('it should toggle modal when settings icon is clicked', async function (assert) {
			await renderComponent();
			assert.notOk(
				NotificationsModal.isVisible,
				'should not render notifications modal initially'
			);
			await ServicebotSettingsPage.header.settingsBtn.click();
			assert.ok(
				NotificationsModal.isVisible,
				'should render notifications modal after clicking on settings icon'
			);
		});

		test('It should hide the subconfig toggle when parent module is in disabled state', async function (assert) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			await renderComponent();
			const configs = ServicebotSettingsPage.featureList.configs;
			const collabConfig = configs.findOneBy('name', 'collaborate-config-card');

			assert.ok(
				collabConfig.subConfig.isVisible,
				'Submodule config is visible'
			);

			await collabConfig.toggleBtn.click();
			assert.notOk(
				collabConfig.subConfig.isVisible,
				'Submodule config is not visible'
			);
		});

		test('it should show setup modal, reset setup query param and show side modal when settings icon is clicked though isSetup arg is true', async function (assert) {
			this.isSetup = true;
			const sinon = getSinonContext();
			sinon.stub(this, 'resetSetupParams');
			await renderComponent();

			assert.ok(
				NotificationsModal.isVisible,
				'should render notifications modal initially'
			);
			assert.ok(
				NotificationsModal.isSetupModal,
				'should render setup notifications modal'
			);
			assert.ok(
				this.resetSetupParams.calledOnce,
				'should reset setup query param'
			);
			await NotificationsModal.submitBtn.click();
			assert.notOk(
				NotificationsModal.isVisible,
				'should close modal after save'
			);
			await ServicebotSettingsPage.header.settingsBtn.click();
			assert.ok(
				NotificationsModal.isVisible,
				'should render notifications modal after clicking on settings icon'
			);
		});

		test('it should show slack setup modal without header, reset setup query param when isSetup arg is true and appName is slack but not enterprise plan', async function (assert) {
			this.isSetup = true;
			this.appName = 'slack';
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Growth'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			const sinon = getSinonContext();
			sinon.stub(this, 'resetSetupParams');
			await renderComponent();

			assert.ok(
				StepperPage.modal.isRendered,
				'should render slack setup stepper modal initially'
			);
			assert.ok(
				this.resetSetupParams.calledOnce,
				'should reset setup query param'
			);
			assert.notOk(
				StepperPage.header.isRendered,
				'should not render stepper-header when not enterprise plan'
			);
		});

		test('it should show slack setup modal, reset setup query param when isSetup arg is true and appName is slack', async function (assert) {
			this.isSetup = true;
			this.appName = 'slack';
			const sinon = getSinonContext();
			sinon.stub(this, 'resetSetupParams');
			await renderComponent();
			assert.ok(
				StepperPage.modal.isRendered,
				'should render slack setup stepper modal initially'
			);
			assert.ok(
				this.resetSetupParams.calledOnce,
				'should reset setup query param'
			);
		});

		test('Should uninstall functionality works properly', async function (assert) {
			this.appName = 'slack';
			const successFlash = spyFlashMessage('success');

			await renderComponent();
			await ServicebotSettingsPage.header.deleteBtn.click();
			assert.ok(
				ServicebotSettingsPage.header.deleteConfirmationPopup.isVisible,
				'should render notifications modal initially'
			);

			await ServicebotSettingsPage.header.confirmButton.click();
			assert.ok(
				successFlash.calledWith(
					this.intl.t(`fs.${this.appName}.info.uninstall_app`)
				),
				'it should display success toast message'
			);
		});

		test('MSP_ENV: Should send tenant_id in query param when uninstalling msteams', async function(assert) {
			assert.expect(3);
			this.appName = MS_TEAMS_APP_TYPE;
			this.model.auth_required = false;
			const tenant_id = "899f0bae-4047-4272-841a-f5c8c83f50e5";
			this.model.id = tenant_id;
			this.store.pushPayload({
				workspace: [MSPClient3]
			});
			const successFlash = spyFlashMessage('success');
			stubCurrentAccount({
				currentWorkspaceId: 3,
				subscription: { subscription_plan: 'Growth' },
				isSingleWsMode: false
			})

			await renderComponent();
			let fetchService = this.owner.lookup('service:fetch');
			let fetchSpy = this.sinon.spy(fetchService, 'request');

			await ServicebotSettingsPage.header.deleteBtn.click();
			await ServicebotSettingsPage.header.confirmButton.click();
			
			const uninstallCall = fetchSpy.getCalls().find(call => {
				const url = call.args[0];
				return url && url.includes('msteams-freshservice/uninstall');
			});
			
			assert.ok(uninstallCall, 'Uninstall request should be made');
			const url = uninstallCall.args[0];
			const urlObj = new URL(url, window.location.origin);
			const tenantId = urlObj.searchParams.get('tenant_id');
			assert.equal(
				tenantId,
				'899f0bae-4047-4272-841a-f5c8c83f50e5',
				'tenant_id query param must be sent in uninstall request'
			);
			
			assert.ok(
				successFlash.calledWith(
					this.intl.t(`fs.${this.appName}.info.uninstall_app`)
				),
				'it should display success toast message'
			);
		});

		test('MSP_ENV: Should not send tenant_id in query param when uninstalling slack', async function(assert) {
			assert.expect(3);
			this.appName = SLACK_APP_TYPE;
			this.model.auth_required = false;
			this.store.pushPayload({
				workspace: [MSPClient3]
			});
			const successFlash = spyFlashMessage('success');
			stubCurrentAccount({
				currentWorkspaceId: 3,
				subscription: { subscription_plan: 'Growth' },
				isSingleWsMode: false
			})

			await renderComponent();

			let fetchService = this.owner.lookup('service:fetch');
			let fetchSpy = this.sinon.spy(fetchService, 'request');

			await ServicebotSettingsPage.header.deleteBtn.click();
			await ServicebotSettingsPage.header.confirmButton.click();
			
			const uninstallCall = fetchSpy.getCalls().find(call => {
				const url = call.args[0];
				return url && url.includes('/api/_/slack') && call.args[1]?.method === 'DELETE';
			});
			
			assert.ok(uninstallCall, 'Uninstall request should be made');
			const url = uninstallCall.args[0];
			const urlObj = new URL(url, window.location.origin);
			const tenantId = urlObj.searchParams.get('tenant_id');
			assert.strictEqual(
				tenantId,
				null,
				'tenant_id query param must NOT be sent in uninstall request for slack'
			);
			
			assert.ok(
				successFlash.calledWith(
					this.intl.t(`fs.${this.appName}.info.uninstall_app`)
				),
				'it should display success toast message'
			);
		});

		test('Should show authorize banner when model has auth_required or upgrade_available', async function (assert) {
			this.sinon.stub(commonUtils, 'openUrl');

			this.model.auth_required = true;
			this.model.upgrade_available = false;

			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.header.authorizeBanner.isVisible,
				'should show the reauth banner on auth_required'
			);

			this.model.auth_required = false;
			this.model.upgrade_available = true;

			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.header.authorizeBanner.isVisible,
				'should show the reauth banner on upgrade_available'
			);

			await ServicebotSettingsPage.header.authorizeBanner.authorizeButton.click();
			assert.ok(
				commonUtils.openUrl.calledOnceWith(
					'/integrations/msteams/oauth?app_upgrade=true'
				),
				'It should redirect to msteams auth page'
			);
		});

		test('Should show surveys when uninstall popup for msteams appears', async function (assert) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Growth'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				temp_features: ['csat_survey_serv']
			});

			await renderComponent();
			await ServicebotSettingsPage.header.deleteBtn.click();

			assert
				.dom(document.querySelector('.ember-modal-body'))
				.hasTextContaining('surveys', 'Survey Name exists');
			assert.ok(
				ServicebotSettingsPage.header.deleteConfirmationPopup.isVisible,
				'should render notifications modal initially'
			);
		});

		test('Should show upgrade button when teams app has lower version', async function (assert) {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Growth'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				temp_features: ['csat_survey_serv'],
				installedApps: {
					msteams: {}
				}
			});

			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.header.upgradeBtnVisible,
				'upgrade btn is visible'
			);
		});

		test('Should close delete confirmation modal on close modal button click', async function (assert) {
			await renderComponent();
			await ServicebotSettingsPage.header.deleteBtn.click();
			assert.ok(
				ServicebotSettingsPage.header.deleteConfirmationPopup.isVisible,
				'should render delete confirmation modal'
			);
			await ServicebotSettingsPage.header.cancelUninstallButton.click();
			assert.notOk(
				ServicebotSettingsPage.header.deleteConfirmationPopup.isVisible,
				'should close delete confirmation modal'
			);
		});

		test('Should show authorize banner at top of page for MSteams', async function (assert) {
			/** For MS Teams: should show banner even for multi workspace accounts */
			this.appName = 'msteams';
			this.model.auth_required = true;
			this.model.upgrade_available = false;

			await renderComponent();
			assert.ok(
				ServicebotSettingsPage.header.authorizeBanner.isVisible,
				'should show the reauth banner for msteams'
			);
		});

		test('Should not show empty features list for non-Slack apps even when feature order is empty (ITSM)', async function (assert) {
			const originalMsteamsFactory = SERVICEBOT_APP_CONSTANTS.msteams;
			this.sinon.stub(SERVICEBOT_APP_CONSTANTS, 'msteams').callsFake(
				(intl, plan, isAdvancedVA, currentAccount, config = {}) => {
					const base = originalMsteamsFactory(
						intl,
						plan,
						isAdvancedVA,
						currentAccount,
						{
							...config,
							appFeaturesRenderOrder: { msteams: [] }
						}
					);
					return { ...base, featureRenderOrder: [] };
				}
			);

			await renderComponent();

			assert
				.dom('[data-test-id="empty-features-list"]')
				.doesNotExist(
					'ITSM non-Slack apps should not render empty features list (early-return for non-multi-workspace apps)'
				);
		});
	}
);

module(
	'Integration | Component | admin/servicebot/settings-page/multi-workspaces',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			this.appName = 'slack';
			this.model = this.server.create('slack-multiworkspace');
			this.sinon = getSinonContext();
			this.isSetup = false;
			this.resetSetupParams = () => {};
		});

		testsInsideWorkspaces({ isInsideWorkspace: true });

		test('Should delete workspace', async function (assert) {
			const successFlash = spyFlashMessage('success');
			//slack delete api stub
			const handleSlackDeleteAPI = () => {
				return {};
			};

			const slackDeleteAPISpy = this.sinon.spy(handleSlackDeleteAPI);
			this.server.delete('/api/_/slack', slackDeleteAPISpy);

			await renderComponent();

			const activeWorkspace = this.model.workspaces[0];
			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);
			await firstPanel.actions.trigger.click();
			await firstPanel.actions.delete.click();

			assert.ok(
				DeleteConfirmationModal.isVisible,
				'Should render delete confirmation modal for workspace'
			);
			assert.ok(
				DeleteConfirmationModal.titleText.includes(
					this.model.workspaces[0].name
				),
				'Modal title is rendered with workspace name'
			);

			await DeleteConfirmationModal.submitButton.click();

			//workspace_id param assertion
			const slackDeleteCall = slackDeleteAPISpy.getCall(0);
			const queryParams = slackDeleteCall.args[1].queryParams; //request info is passed as second argument
			assert.equal(
				queryParams.workspace_id,
				activeWorkspace.id,
				'should pass respective workspace id in query param on deleting slack workspace'
			);

			//success msg assertion
			assert.ok(
				successFlash.calledWith(
					this.intl.t('fs.servicebot.workspaces.delete_success', {
						workspace: activeWorkspace.name
					}),
					{ htmlSafe: true }
				),
				'it should display success toast message on delete workspace success'
			);

			//close modal after success
			assert.notOk(
				DeleteConfirmationModal.isVisible,
				'Should close delete confirmation modal on success'
			);
		});

		test('Should open workspace notifications modal', async function (assert) {
			await renderComponent();

			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);
			await firstPanel.actions.trigger.click();
			await firstPanel.actions.notification.click();

			assert.ok(
				firstPanel.actions.notification.isVisible,
				'should open notification modal'
			);
		});

		test('Should toggle workspaces on selection and set activeWorkspaceId', async function (assert) {
			this.installedWorkspaceId = this.model.workspaces[1].id; // Simulate second panel just installed

			await renderComponent();

			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);
			const secondPanel = MultiWorkspace.accordion.items.objectAt(1);

			assert.ok(secondPanel.isExpanded, 'Second panel expanded on load');

			await firstPanel.trigger.click();

			assert.notOk(
				secondPanel.isExpanded,
				'First panel closed, on clicking second'
			);
			assert.ok(
				firstPanel.isExpanded,
				'Second panel opened, on clicking second'
			);
		});

		test('Should show authorize banner when workspace has auth_required or upgrade_available', async function (assert) {
			this.sinon.stub(commonUtils, 'openUrl');
			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);

			this.model.workspaces[0].auth_required = true;
			this.model.workspaces[0].upgrade_available = false;

			await renderComponent();
			assert.ok(
				firstPanel.authBanner.isVisible,
				'should show the reauth banner on auth_required'
			);

			this.model.workspaces[0].auth_required = false;
			this.model.workspaces[0].upgrade_available = true;

			await renderComponent();
			assert.ok(
				firstPanel.authBanner.isVisible,
				'should show the reauth banner on upgrade_available'
			);

			await firstPanel.authBanner.authButton.click();
			const firstWorkspaceId = this.model.workspaces[0].id;
			assert.ok(
				commonUtils.openUrl.calledOnceWith(
					`/integrations/service_bot/slack/oauth?app_upgrade=true&workspace_id=${firstWorkspaceId}`
				),
				'It should redirect to slack auth page'
			);
		});

		test('Should open the second workspace, once first one thats already open is deleted', async function (assert) {
			// Set the second workspace to controlled rollout, first one is not in controlled rollout
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			this.model.workspaces[1].feature_configs[0].configs.testing_mode = true;

			await renderComponent();

			// Simulate modal deletion (auto sets the next available workspace as active on first one delete)
			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);
			await firstPanel.actions.trigger.click();
			await firstPanel.actions.delete.click();
			await DeleteConfirmationModal.submitButton.click();

			// Simulate route refresh, by re-rendering component with one workspace deleted (this is done in route file)
			this.set('model', {...this.model, workspaces: [this.model.workspaces[1]]});
			await renderComponent();

			// Toggle on VA
			await firstPanel.vaToggle.click();

			// Second workspace becomes firstPanel, as first is deleted.
			assert.ok(firstPanel.isExpanded, 'Second panel is auto expanded');
			assert.ok(firstPanel.testPeriodLaunchAll.isVisible, 'Second panel has controlled rollout');
		});

		test('Should open the first workspace, once second one thats open is deleted', async function (assert) {
			// Set the second workspace to controlled rollout, first one is not in controlled rollout
			stubCurrentAccount({
				subscription: {
					subscription_plan: 'Enterprise'
				},
				isSingleWsMode: false,
				currentWorkspaceId: 1
			});
			this.model.workspaces[1].feature_configs[0].configs.testing_mode = true;
			this.installedWorkspaceId = this.model.workspaces[1].id;

			await renderComponent();

			// Simulate modal deletion (auto sets the next available workspace as active on first one delete)
			const firstPanel = MultiWorkspace.accordion.items.objectAt(0);
			const secondPanel = MultiWorkspace.accordion.items.objectAt(1);
			await secondPanel.actions.trigger.click();
			await secondPanel.actions.delete.click();
			await DeleteConfirmationModal.submitButton.click();

			// Simulate route refresh, by re-rendering component with one workspace deleted (this is done in route file)
			this.set('model', {...this.model, workspaces: [this.model.workspaces[1]]});
			await renderComponent();

			// Toggle on VA
			await firstPanel.vaToggle.click();

			// Second workspace becomes firstPanel, as first is deleted.
			assert.ok(firstPanel.isExpanded, 'Second panel remains expanded');
			assert.ok(firstPanel.testPeriodLaunchAll.isVisible, 'Second panel remains with controlled rollout');
		});

		test('Should show empty features list for ITSM when additional workspace has no feature rows', async function (assert) {
			const originalSlackFactory = SERVICEBOT_APP_CONSTANTS.slack;
			this.sinon.stub(SERVICEBOT_APP_CONSTANTS, 'slack').callsFake(
				(intl, plan, isAdvancedVA, currentAccount, config = {}) => {
					const base = originalSlackFactory(
						intl,
						plan,
						isAdvancedVA,
						currentAccount,
						{
							...config,
							appFeaturesRenderOrder: {
								slack: ['collaborate', 'on_call_management', 'surveys']
							}
						}
					);
					return {
						...base,
						featureRenderOrder: ['collaborate', 'on_call_management', 'surveys']
					};
				}
			);

			await renderComponent();

			const secondPanel = MultiWorkspace.accordion.items.objectAt(1);
			await secondPanel.trigger.click();
			assert.ok(secondPanel.isExpanded, 'Second panel is expanded');
			assert.ok(secondPanel.emptyFeaturesList.isVisible, 'Should show empty features list for ITSM');
			assert.equal(
				secondPanel.emptyFeaturesList.text.trim(),
				this.intl.t('fs.servicebot.no_features_for_workspace').trim(),
				'Should show empty features list text'
			);
		});

		test('MSP_ENV: Should show empty features list', async function (assert) {
			await renderComponent();
			const secondPanel = MultiWorkspace.accordion.items.objectAt(1);
			await secondPanel.trigger.click();
			assert.ok(secondPanel.isExpanded, 'Second panel is expanded');
			assert.ok(secondPanel.emptyFeaturesList.isVisible, 'Should show empty features list');
			assert.equal(secondPanel.emptyFeaturesList.text, this.intl.t('fs.servicebot.no_features_for_workspace'), 'Should show empty features list text');
		});
	}
);
