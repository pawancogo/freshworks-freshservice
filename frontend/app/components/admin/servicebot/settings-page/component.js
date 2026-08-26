import { getOwner } from '@ember/application';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { capitalize } from '@ember/string';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { SERVICEBOT_APP_CONSTANTS } from 'freshservice/constants/admin/servicebot/app_constants';
import { openUrl } from 'freshservice/utils/common';
import {
	CONFIG_DATA,
	getFeatureTitles
} from 'freshservice/utils/modules/servicebot/get-config-details';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';
import TestModeUtils from 'freshservice/utils/modules/servicebot/testmode.utils';
import VASettingsUtils from 'freshservice/utils/modules/servicebot/settings-page.utils';
import { APP_TYPE as SLACK_APP_TYPE, SLACK_FEATURES_RENDER_ORDER, SLACK_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/slack';
import { APP_TYPE as MS_TEAMS_APP_TYPE, TEAMS_FEATURES_RENDER_ORDER, APP_SCREENSHOTS as MS_TEAMS_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/msteams';
import { APP_TYPE as GCHAT_APP_TYPE, GCHAT_FEATURES_RENDER_ORDER, GCHAT_APP_SCREENSHOTS } from 'freshservice/constants/admin/servicebot/gchat';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class ServicebotSettingsPageComponent extends Component {
	@service intl;
	@service currentAccount;
	@service flashMessages;
	@service fetch;
	@service router;

	//Value set in constructor
	@tracked initialOpenWorkspaceId;

	@tracked showSetupModal = this.args.isFromInstallPage === true;
	@tracked activeWorkspaceId = this.initialOpenWorkspaceId;
	/**
	 * modalWorkspaceId is initially set to recently installed slack workspace as to show
	 * Notification modal / Stepper modal on setup
	 */
	@tracked modalWorkspaceId = this.initialOpenWorkspaceId;
	@tracked showNotificationsModal = false;
	@tracked showDeleteConfirmation = false;
	@tracked showStepperModal = false;
	@tracked showOnlyUsers = false;
	@tracked showCreateChannel = false;

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appFeaturesRenderOrder() {
		return {
			[SLACK_APP_TYPE]: SLACK_FEATURES_RENDER_ORDER,
			[MS_TEAMS_APP_TYPE]: TEAMS_FEATURES_RENDER_ORDER,
			[GCHAT_APP_TYPE]: GCHAT_FEATURES_RENDER_ORDER
		};
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get appScreenshots() {
		return {
			[SLACK_APP_TYPE]: SLACK_APP_SCREENSHOTS,
			[MS_TEAMS_APP_TYPE]: MS_TEAMS_APP_SCREENSHOTS,
			[GCHAT_APP_TYPE]: GCHAT_APP_SCREENSHOTS
		};
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showEmptyFeaturesList() {
		// we are showing this for msp
		return false;
	}

	appConstants = SERVICEBOT_APP_CONSTANTS[this.args.appName](
		this.intl,
		this.currentAccount.subscription.subscription_plan,
		this.currentAccount.hasTempFeature('mee_legacy_va_migrate'),
		this.currentAccount,
		{
			appFeaturesRenderOrder: this.appFeaturesRenderOrder,
			appScreenshots: this.appScreenshots
		}
	);
	app = this.appConstants.appDetails;
	APIMappings = this.appConstants.APIMappings;
	appConfig = CONFIG_DATA[this.args.appName](this.intl, this.currentAccount);
	authUrl = this.appConstants.authUrl;
	learnMoreAuthInfo = this.appConstants.learnMoreAuthInfo;
	accountFeatures = this.appConstants.accountFeatures;
	parentRoutePath = this.appConstants.parentRoutePath;
	virtualAgent = capitalize(
		this.intl.t(
			`fs.servicebot.${
				this.currentAccount.hasTempFeature('mee_legacy_va_migrate')
					? 'freddy_ai_agent'
					: 'virtual_agent'
			}`
		)
	);

	get breadcrumbs() {
		return [{
			title: this.args.title,
			testId: 'servicebot-settings-page-title'
		}]
	}

	get classNames() {
		return this.args.classNames
			? `servicebot-app ${this.args.classNames}`
			: 'servicebot-app';
	}

	get canShowReAuthButton() {
		return (
			!(this.isMultiSlackWorkspaceApplicable) &&
			!this.isGchatApp &&
			VASettingsUtils.shouldShowReAuth(this.args.model)
		);
	}

	get notificationComponentPath() {
		return `admin/servicebot/${this.args.appName}/notifications-modal`;
	}

	get isEnterprisePlan() {
		return this.currentAccount.subscription.subscription_plan === 'Enterprise';
	}

	get accountFeatureTitles() {
		// getFeatureTitles defaults to fs.msteams (Slack + MS Teams).
		return getFeatureTitles(
			this.intl,
			this.accountFeatures,
			{ virtualAgent: this.virtualAgent },
			this.isGchatApp ? this.appConstants.modulePrefix : undefined
		);
	}

	/**
	 * Stepper modal has notifications + channel tabs
	 * Test mode flow, already has a channel entry flow
	 * So to not confuse users, avoiding stepper modal if test mode is on
	 * hasStepper - true if Slack page
	 */
	get shouldShowStepperModal() {
		return this.appConstants.hasStepper && !this.isActiveCardInTestMode;
	}

	constructor() {
		super(...arguments);

		//This should be set before resetting setup params, hence we are having it in constructor
		this.setInitialOpenWorkspaceId();

		this.showSetupOnInstall();
		this.args.resetSetupParams();
	}

	get isMultiSlackWorkspaceApplicable() {
		return this.args.appName === 'slack';
	}

	/**
	 * Multi-workspace Slack: show empty-state copy when this workspace has no feature rows
	 * (e.g. AI Agent Studio removes virtual_agent from order for additional workspaces).
	 */
	@action
	shouldShowEmptyWorkspaceFeatureMessage(workspace) {
		if (!this.isMultiSlackWorkspaceApplicable) return false;
		const featuresToRender = workspace?.featuresToRender;
		return Array.isArray(featuresToRender) && featuresToRender.length === 0;
	}

	get isGchatApp() {
		return this.args.appName === 'gchat';
	}

	/**
	 * CONTROLLED ROLLOUT
	 * If workspaces, whichever one is open is active card
	 * If no workspaces, there's only one set of cards in the page
	 */
	get isActiveCardInTestMode() {
		return this.isMultiSlackWorkspaceApplicable
			? TestModeUtils.isWorkspaceInTestMode(
					this.args.model,
					this.activeWorkspaceId
			  )
			: TestModeUtils.isPageInTestMode(this.args.model);
	}

	/**
	 * CONTROLLED ROLLOUT
	 * For the active card (page/opened workspace), fetch list of controlled rollout users
	 */
	// TODO: Add a unit test where on close of modal, users are added
	get activeCardTestModeUsers() {
		return this.isMultiSlackWorkspaceApplicable
			? TestModeUtils.getWorkspaceTestModeUsers(
					this.args.model,
					this.activeWorkspaceId
			  )
			: TestModeUtils.getPageTestModeUsers(this.args.model);
	}

	get activeCardChannelInfo() {
		return this.isMultiSlackWorkspaceApplicable
			? TestModeUtils.getWorkspaceTestChannelInfo(
					this.args.model,
					this.activeWorkspaceId
			  )
			: TestModeUtils.getPageTestChannelInfo(this.args.model);
	}

	setInitialOpenWorkspaceId() {
		/**
		 * On page load, if a workspace was just installed, open that by default. Else open first one
		 * this.args.installedWorkspaceId will be reset to remove the query param from url but still the value needs to be retained, hence this should be executed before resetting setup params
		 */
		this.initialOpenWorkspaceId =
			this.args.installedWorkspaceId || this.workspaces?.[0]?.id;
	}

	/**
	 * SETUP MODALS
	 * If just now installed app/workspace, show notifications setup
	 * Stepper modal - 2 steps, Notifications + channel
	 * Notifications modal - Only notifications (slider)
	 */
	showSetupOnInstall() {
		if (this.args.isFromInstallPage) {
			this.shouldShowStepperModal
				? this.toggleStepperModal()
				: this.toggleNotificationsModal();
		}
	}

	/**
	 * SETUP MODALS
	 * Opens just after install (Only for slack, unless in test mode)
	 */
	@action
	toggleStepperModal() {
		this.showStepperModal = !this.showStepperModal;
	}

	/** Opens just after install (For ms teams, or for slack in test mode) */
	@action
	toggleNotificationsModal() {
		this.showNotificationsModal = !this.showNotificationsModal;
	}

	/**
	 * WORKSPACE ACCORDIONS
	 * List of workspaces, from main page config. If slack settings page, has multi workspace flag, all features come as below list
	 */
	get workspaces() {
		return WorkspaceUtils.getWorkspaceConfigs(this.args.model);
	}

	/**
	 * WORKSPACE ACCORDIONS
	 * On opening a workspace, set it activeWorkspaceId. All card actions will use that workspace's id
	 */
	@action
	onOpenWorkspace(openedAccordionId) {
		this.activeWorkspaceId = openedAccordionId;
	}

	get showUserChannelConfigModal() {
		return (
			this.showCreateChannel || this.showOnlyUsers
		);
	}

	get activeWorkspaceName() {
		return WorkspaceUtils.getWorkspaceName(
			this.activeWorkspaceId,
			this.workspaces
		);
	}

	get modalWorkspaceName() {
		return WorkspaceUtils.getWorkspaceName(
			this.modalWorkspaceId,
			this.workspaces
		);
	}

	@action
	onAddUsers() {
		this.showOnlyUsers = true;
		this.showCreateChannel = true;
	}

	@action
	onVAToggleChange(toggleValue) {
		if (this.args.appName !== 'slack') {
			VASettingsUtils.setAdvanvedVAFlag(this.args.model, toggleValue);
		} else {
			WorkspaceUtils.setAdvanvedVAFlag(
				this.args.model,
				this.activeWorkspaceId,
				toggleValue
			);
		}
	}

	@action
	onEditUsers() {
		this.showOnlyUsers = true;
		this.showCreateChannel = false;
	}

	@action
	onCreateTestChannel() {
		this.showCreateChannel = true;
		this.showOnlyUsers = false;
	}

	@action
	closeConfigModalAction() {
		this.initialOpenWorkspaceId = this.activeWorkspaceId;
		this.showOnlyUsers = false;
		this.showCreateChannel = false;
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get deleteAPI() {
		return this.appConstants.deleteAPI;
	}

	@action
	onDeleteClick(successCallback, workspaceId) {
		let isPublicUrl = true;
		let url = this.deleteAPI;
		let options = { method: 'DELETE' };
		let firstOpenWsWasDeleted =
			workspaceId === this.workspaces?.[0]?.id &&
			workspaceId === this.activeWorkspaceId;
		let nonFirstOpenWsWasDeleted =
			workspaceId !== this.workspaces?.[0]?.id &&
			workspaceId === this.activeWorkspaceId;

		if (workspaceId) {
			const queryParams = new URLSearchParams({ workspace_id: workspaceId });
			url += `?${queryParams.toString()}`;
		}

		this.fetch
			.request(url, options, isPublicUrl)
			.then(() => {
				successCallback?.();

				//Redirecting the parent route
				let teamsController = getOwner(this).lookup(
					`controller:${this.parentRoutePath}`
				);
				teamsController.set('model', null);

				if (firstOpenWsWasDeleted) {
					this.initialOpenWorkspaceId = this.workspaces?.[1]?.id;
					this.activeWorkspaceId = this.initialOpenWorkspaceId;
				} else if (nonFirstOpenWsWasDeleted) {
					this.initialOpenWorkspaceId = this.workspaces?.[0]?.id;
					this.activeWorkspaceId = this.initialOpenWorkspaceId;
				}

				getOwner(this).lookup(`route:${this.parentRoutePath}`).refresh();
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}

	@action
	onLaunchToEveryone() {
		this.initialOpenWorkspaceId = this.activeWorkspaceId;
		getOwner(this).lookup(`route:${this.parentRoutePath}`).refresh();
	}

	@action
	openReAuthorizeUrl() {
		const authUrlParams = new URLSearchParams({ app_upgrade: 'true' });
		if (this.activeWorkspaceId) {
			authUrlParams.set('workspace_id', this.activeWorkspaceId);
		}

		const url = `${this.authUrl}?${authUrlParams.toString()}`;
		openUrl(url);
	}

	@action
	onDeleteModalClose() {
		this.showDeleteConfirmation = false;
	}

	@action
	onDeleteModalSubmit() {
		this.onDeleteClick(this.onUninstallSuccess);
	}

	@action
	setModalWorkspaceId(workspaceId) {
		this.modalWorkspaceId = workspaceId;
	}

	@action
	onUninstallSuccess() {
		this.showDeleteConfirmation = false;
		this.flashMessages.success(
			this.intl.t(`fs.${this.args.appName}.info.uninstall_app`)
		);
	}

	@action
	manageWorkspaceNotifications(workspaceId) {
		this.setModalWorkspaceId(workspaceId);
		this.showNotificationsModal = true;
	}
}
