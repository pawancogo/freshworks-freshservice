import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import {
	getSinonContext,
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { CONFIG_DATA } from 'freshservice/utils/modules/servicebot/get-config-details';
import page from 'freshservice/tests/pages/components/admin/servicebot/settings/workspaces/workspace-accordion';
import { APP_TYPE as MS_TEAMS_APP_TYPE } from 'freshservice/constants/admin/servicebot/msteams';
import deleteConfirmationModal from 'freshservice/tests/pages/components/admin/servicebot/settings/delete-confirmation-modal';
import ServicebotSettingsPage from 'freshservice/tests/pages/components/admin/servicebot/settings-page';
import { module, test } from 'qunit';

module(
	'Integration | Component | admin/servicebot/settings-page/workspaces',
	function (hooks) {
		const accordion = page.accordion;

		const STUB_ACCOUNT = {
			installedApps:{
				service_bot_slack: true
			},
			features: ["virtual_agent"],
			subscription: { subscription_plan: 'Enterprise' }
		};

		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);

		function renderComponent() {
			return render(hbs`
				<Admin::Servicebot::SettingsPage::Workspaces
					@workspaces={{this.workspaces}}
					@deleteWorkspace={{this.onDeleteClick}}
					@manageWorkspaceNotifications={{this.onOpenNotifsClick}}
					@accountFeatures={{this.accountFeatures}}
					@appConfig={{this.appConfig}}
					@appType={{this.appType}}
					@featureRenderOrder={{this.featureRenderOrder}}
					@firstWorkspaceFeatures={{this.firstWorkspaceFeatures}}
					@model={{this.model}}
					@appConstants={{this.appConstants}}
					as |workspace|
				>
          {{#each workspace.featuresToRender as |feature|}}
						<Admin::Servicebot::ConfigCard
							@feature={{feature}}
							@model={{this.model}}
							@featureConfig={{get this.appConfig feature}}
							@isSettingsPage={{true}}
							@appName={{this.appName}}
							@appType={{this.appType}}
							@virtualAgent={{this.virtualAgent}}
							@updateFeatureState={{workspace.updateFeatureState}}
							@workspaceId={{workspace.id}}
							@workspaceName={{workspace.name}}
						/>
					{{/each}}
        </Admin::Servicebot::SettingsPage::Workspaces>
			`);
		}

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
			//current-account stub
			stubCurrentAccount(STUB_ACCOUNT);
			this.intl = this.owner.lookup('service:intl');
			this.currentAccount = this.owner.lookup('service:current-account');

			//slack api response
			this.model = this.server.create('slack-multiworkspace');
			this.appType = MS_TEAMS_APP_TYPE;

			//props
			this.workspaces = this.model.workspaces;

			this.featureRenderOrder = [
				"virtual_agent",
				"collaborate",
				"on_call_management",
				"surveys"
			];

			this.firstWorkspaceFeatures = [
				"on_call_management",
				"surveys",
				"collaborate"
			];

			this.accountFeatures = [
				"ticket_notifications",
				"contextual_collaboration",
				"on_call_management",
				"virtual_agent"
			];

			this.appName = 'Slack';
			this.virtualAgent = 'virtual agent';
			this.appConfig = CONFIG_DATA['slack'](this.intl, this.currentAccount);

		this.appConstants={
			sidePane: {
				customizeBot: {
					customizeBotText: 'fs.slack.info.customize_bot'
				},
			},
		};
		});

		test('Should render an accordion list of workspaces, first one expanded by default', async function (assert) {
			assert.expect(2);
			await renderComponent();
			const firstPanel = accordion.items.objectAt(0);

			assert.ok(accordion.isVisible, 'Accordion rendered');
			assert.equal(firstPanel.title, this.workspaces[0].name, 'Title rendered');
		});

		test('Should close other panels on opening one panel', async function (assert) {
			await renderComponent();

			const firstPanel = accordion.items.objectAt(0);
			const secondPanel = accordion.items.objectAt(1);

			await secondPanel.trigger.click();

			assert.notOk(firstPanel.isExpanded, 'Other panel closed');
			assert.ok(secondPanel.isExpanded, 'Clicked panel is opened');
		});

		test('Should trigger callback on notification action click', async function (assert) {
			this.onOpenNotifsClick = this.sinon.spy();

			await renderComponent();

			const firstPanel = accordion.items.objectAt(0);
			await firstPanel.actions.trigger.click();
			await firstPanel.actions.notification.click();

			assert.ok(
				this.onOpenNotifsClick.calledOnce,
				'Notification action callback triggered'
			);
		});

		test('Should render customize bot button as a button and trigger navigation on click', async function (assert) {
			await renderComponent();
			const customizeUrl = this.workspaces[0].customize_url;
			const firstPanel = accordion.items.objectAt(0);
			await firstPanel.actions.trigger.click();

			assert.ok(firstPanel.actions.customizeBtn.isVisible, 'Customize bot button is visible');

			// Spy on window.open
			const windowOpenSpy = this.sinon.spy(window, 'open');
			await firstPanel.actions.customizeBtn.click();

			assert.ok(windowOpenSpy.calledOnce, 'window.open called on button click');
			assert.ok(windowOpenSpy.calledWith(customizeUrl), 'window.open called with correct url');
		});

		test('Should render respective features in first and other workspaces', async function (assert) {
			await renderComponent();

			const firstWorkspaceConfigs = ServicebotSettingsPage.featureList.getWorkspaceFeatures(this.workspaces[0].id);
			const secondWorkspaceConfigs = ServicebotSettingsPage.featureList.getWorkspaceFeatures(this.workspaces[1].id);

			const isAllConfigsRenderedInFirst=firstWorkspaceConfigs.every((config, index)=>config===this.featureRenderOrder[index]);

			const isOnlyAllowedConfigsRenderedInSecond = secondWorkspaceConfigs.every(config=>!this.firstWorkspaceFeatures.includes(config));

			assert.ok(isAllConfigsRenderedInFirst, 'should render all configs in first workspace');
			assert.ok(isOnlyAllowedConfigsRenderedInSecond, 'should not render first workspace features in other workspace');
		});

		test('Should render respective features if no workspace available', async function (assert) {
			this.model.feature_configs = this.model.workspaces[0].feature_configs; //Using configs of first workspace
			this.workspaces = []; //Resetting workpsaces

			await renderComponent();

			const renderedConfigs = ServicebotSettingsPage.featureList.getFeatureNameFromConfigs();
			const isAllConfigsRendered=renderedConfigs.every((config, index)=>config===this.featureRenderOrder[index]);

			assert.ok(isAllConfigsRendered, 'should render all configs');
		});
		module('delete-confirmation-modal', function (hooks) {
			setupTranslations(hooks);

			async function openDeleteModal(){
				const accordionPanel = accordion.items.objectAt(0);
				await accordionPanel.actions.trigger.click();
				await accordionPanel.actions.delete.click();
			}

			function isNotificationTitleListed(intl){
				const featureTitles = deleteConfirmationModal.featuresTitles.map(feature=>feature.title);
				return featureTitles.includes(intl.t('fs.msteams.feature_mapping.ticket_notifications'));
			}

			test('Should trigger delete modal on delete action click', async function (assert) {
				this.onDeleteClick = this.sinon.spy();
	
				await renderComponent();
				await openDeleteModal();
	
				assert.ok(
					deleteConfirmationModal.isVisible,
					'Delete action opened confirmation modal'
				);
			});
	
			test('Should disable delete workspace option when only one workspace is available', async function (assert) {
				this.intl = this.owner.lookup('service:intl');
	
				this.workspaces = this.workspaces.slice(0,1); //Now it contains only one workspace
	
				await renderComponent();
	
				const firstPanel = accordion.items.objectAt(0);
				await firstPanel.actions.trigger.click();
	
				assert.ok(
					firstPanel.actions.delete.isDisabled,
					'Should disable delete workspace button'
				);
	
				await firstPanel.actions.delete.hover();
				await settled();
				
				// Wait for tooltip animation
				await new Promise(resolve => setTimeout(resolve, 350));

				const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
				assert.ok(
					tooltipElement,
					'Tooltip should be visible'
				);
				assert.equal(
					tooltipElement.textContent.trim(),
					this.intl.t('fs.servicebot.workspaces.delete_disabled_tooltip'),
					'should show expected message on tooltip'
				);
			});
	
			test('Should close delete modal on cancel', async function (assert) {
	
				await renderComponent();
				await openDeleteModal();

				assert.ok(
					deleteConfirmationModal.isVisible,
					'Should render delete confirmation modal'
				);
	
				await deleteConfirmationModal.cancelButton.click();
	
				assert.notOk(
					deleteConfirmationModal.isVisible,
					'Should close delete confirmation modal'
				);
			});
	
			test('Should update feature titles in delete confirmation modal on toggle a feature', async function (assert) {
				await renderComponent();
				await openDeleteModal();
	
				const initiallyRenderedFeaturesLength = deleteConfirmationModal.featuresTitles.length;
	
				//closing modal
				await deleteConfirmationModal.cancelButton.click();
	
				const configs = ServicebotSettingsPage.featureList.configs;
				const virtualAgentConfig = configs.filterBy('name', 'virtual_agent-config-card')[0];
				await virtualAgentConfig.toggleBtn.click();
	
				//opening the modal
				await openDeleteModal();
	
				const updatedFeaturesLength = deleteConfirmationModal.featuresTitles.length;
	
				assert.notEqual(initiallyRenderedFeaturesLength, updatedFeaturesLength, 'should update feature titles in delete confirmation modal');
			});
	
			test('Should not show notification feature title in delete confirmation modal if no notification is enabled', async function (assert) {
				//Resetting all notification configs
				const VAConfig = this.model.workspaces[0].feature_configs[0].configs;
				VAConfig.notifications = {}; 
				VAConfig.mandate_business_rules = false;
	
				await renderComponent();
				await openDeleteModal();
	
				assert.notOk(isNotificationTitleListed(this.intl), 'should not show notification feature title in delete confirmation modal');
			});
	
			test('Should contain notification title if atleast mandate_business_rules config is enabled', async function (assert) {
				const VAConfig = this.model.workspaces[0].feature_configs[0].configs;
				
				//Resetting notification configs
				VAConfig.notifications = {};
				
				//Using only Business rule
				VAConfig.mandate_business_rules = true;
	
				await renderComponent();
				await openDeleteModal();
	
				assert.ok(isNotificationTitleListed(this.intl), 'should show notification feature title in delete confirmation modal');
			});
	
			test('Should contain notification title if atleast one notification config is enabled', async function (assert) {
				const VAConfig = this.model.workspaces[0].feature_configs[0].configs;
				
				//Using only sr_approval notification config
				VAConfig.notifications = {sr_approval: true};
				
				//Resetting Business rule configs
				VAConfig.mandate_business_rules = false;
	
				await renderComponent();
				await openDeleteModal();
	
				assert.ok(isNotificationTitleListed(this.intl), 'should show notification feature title in delete confirmation modal');
			});
		});
	}
);
