import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import WorkspaceUtils from 'freshservice/utils/modules/servicebot/workspaces.utils';
import {
	getFeatureConfig,
	getEnabledFeatureTitles
} from 'freshservice/utils/modules/servicebot/get-config-details';
import { ACCOUNT_FEATURE_TO_CONFIG_MAP, ALWAYS_ENABLED_FEATURES } from 'freshservice/constants/admin/servicebot/common';

export default class VAWorkspaces extends Component {
	@service intl;
	@service flashMessages;
	@service currentAccount;

	/** Translations  */
	tKeyBase = 'fs.servicebot.controlled_rollout.workspaces';
	tKeys = {};

	/** Inputs */
	workspaceElemRefMap = {};
	getFeatureConfigHandler = { 'ticket_notifications': this.getNotificationFeatureConfig }
	workspacesfeatureState = this.constructWorkspacesFeatureState;
	/** Consts */
	configsCardComponent = 'admin/servicebot/settings-page/workspaces/configs';
	
	@tracked activeWorkspaceId;
	@tracked showDeleteConfirmation;

	//Using getter to track changes in workspaces argument
	get workspaces(){
		return this.args.workspaces || [];
	}

	get accountFeatures() {
		//Features that are available in the account and are rendered in this order in the delete confirmation modal
		return this.args.accountFeatures;
	}

	get featureRenderOrder(){
		//Features should be rendered in this order
		return this.args.featureRenderOrder;
	}

	get enabledFeatureTitles() {
		const workspaceConfig = this.workspacesfeatureState[this.activeWorkspaceId];
		return getEnabledFeatureTitles(
			this.intl,
			this.accountFeatures,
			workspaceConfig,
			{ virtualAgent: this.args.virtualAgent }
		);
	}

	get disableDeleteWorkspace() {
		return this.args.workspaces.length === 1;
	}

	get activeWorkspaceName() {
		return WorkspaceUtils.getWorkspaceName(this.activeWorkspaceId, this.workspaces);
	}

	/**
	 * RENDER ONLY ON FIRST WORKSPACE
	 * if the given workspace is the first workspace
	 */
	get constructWorkspacesFeatureState() {
		const allWorkspaceConfigs = {};
		this.workspaces.forEach((workspace) => {
			allWorkspaceConfigs[workspace.id] = this.getWorkspaceConfig(workspace.id);
		});

		return allWorkspaceConfigs;
	}
	
	/**
	 * RENDER ONLY ON FIRST WORKSPACE
	 * features other than first workspace features
	 */
	get otherWorkspaceFeatures(){
		return this.featureRenderOrder.filter((feature) => {
			return !this.args.firstWorkspaceFeatures?.includes(feature)
		});
	}

	@action
	expandedOnInit(workspaceId) {
		return this.args.initialOpenWorkspaceId === workspaceId;
	}

	shouldShowReAuth(workspaceConfig) {
		return WorkspaceUtils.shouldShowReAuth(workspaceConfig);
	}

	getWorkspaceConfig(workspaceId) {
		const workspaceFeatures = this.getWorkspaceFeatures(workspaceId);
		let workspaceConfigs = {};

		this.accountFeatures?.forEach((feature) => {
			feature = ACCOUNT_FEATURE_TO_CONFIG_MAP[feature] || feature;

			if(!workspaceFeatures.includes(feature)) return;

			workspaceConfigs[feature] = this.getFeatureConfigData(feature, workspaceId);
		});

		return workspaceConfigs;
	}

	getFeatureConfigData(feature, workspaceId) {
		
		if (this.args.appConfig[feature]) {
			return getFeatureConfig({
				apiData: this.args.model,
				appType: this.args.appType,
				plan: this.currentAccount.subscription.subscription_plan,
				configData: Object.assign({}, this.args.appConfig[feature]),
				workspaceId: workspaceId,
				currentAccount: this.currentAccount
			});
		}

		return this.getFeatureConfigHandler[feature]?.(workspaceId);
	}

	/**
	 * REMOVE WORKSPACE
	 * List of workspace features to be listed on the delete confirmation modal
	 */
	getWorkspaceFeatures(workspaceId){
		const featuresToRender = this.getWorkspaceFeaturesToRender(workspaceId);
		return [...ALWAYS_ENABLED_FEATURES, ...featuresToRender];
	}

	/**
	 * RENDER ONLY ON FIRST WORKSPACE
	 * if the given workspace is the first workspace
	 */
	isFirstWorkspace(workspaceId) {
		return this.workspaces[0]?.id === workspaceId;
	}

	/**
	 * RENDER ONLY ON FIRST WORKSPACE
	 * features to be rendered for the given workspace
	 */
	@action
	getWorkspaceFeaturesToRender(workspaceId) {
		if(this.isFirstWorkspace(workspaceId)){
			return this.featureRenderOrder;
		}

		return this.otherWorkspaceFeatures;
	}

	@action
	getNotificationFeatureConfig(workspaceId) {
		const notificationConfigs = WorkspaceUtils.getVANotificationConfigs(this.args.model, workspaceId);
		const mandateBusinessRules = WorkspaceUtils.getMandateBusinessRules(this.args.model, workspaceId);
		const isNotificationsEnabled = mandateBusinessRules || Object.values(notificationConfigs).some(Boolean);
		
		return {
			state: isNotificationsEnabled
		};
	}

	/** TODO: Existing accordion is inextensible and has issues in reading expanded state.
	 * We need only 1 panel expanded at a time, so doing artificially with dom.
	 * Once a new accordion is written, this needs to be re-updated
	 */
	@action
	onShow(accordionItem) {
		this.args.onOpenWorkspace?.(accordionItem?.name || null);
		Object.keys(this.workspaceElemRefMap).forEach((workspaceId) => {
			const panelRef = this.workspaceElemRefMap[workspaceId];

			if (
				workspaceId !== accordionItem.name &&
				panelRef?.classList?.contains('ui-accordion-item-expanded')
			) {
				panelRef.querySelector('.ui-accordion-header-trigger')?.click();
			}
		});
	}

	@action
	onItemLoad(workspaceId, elementRef) {
		this.workspaceElemRefMap[workspaceId] = elementRef;
	}

	@action
	onDeleteWorkspaceClick(workspaceId) {
		this.activeWorkspaceId = workspaceId;
		this.showDeleteConfirmation = true;
	}

	@action
	onManageNotificationsClick(workspaceId) {
		this.activeWorkspaceId = workspaceId;
		this.args.manageWorkspaceNotifications(workspaceId);
	}

	@action
	closeDeleteModal() {
		this.showDeleteConfirmation = false;
		this.activeWorkspaceId = null;
	}

	@action
	onDeleteSuccess() {
		this.flashMessages.success(
			this.intl.t('fs.servicebot.workspaces.delete_success', {
				workspace: this.activeWorkspaceName
			}),
			{ htmlSafe: true }
		);
		this.closeDeleteModal();
	}

	@action
	onDeleteModalSubmit() {
		this.args.deleteWorkspace(this.onDeleteSuccess, this.activeWorkspaceId);
	}

	@action
	updateFeatureState(workspaceId, feature, state) {
		if (this.workspacesfeatureState?.[workspaceId]?.[feature]) {
			this.workspacesfeatureState[workspaceId][feature].state = state;
		}
	}
}
