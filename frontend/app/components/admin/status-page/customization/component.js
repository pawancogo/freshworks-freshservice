import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/customization/tabs';
import { CUSTOMIZATION_TAB_COMPONENTS } from 'freshservice/constants/admin/status-page/preview';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageCustomizationComponent extends Component {
	tabSettings;

	@reads('router.currentRoute.name') currentRouteName;

	@tracked components = CUSTOMIZATION_TAB_COMPONENTS;

	@service router;
	@service intl;
	@service currentAccount;
	@service('status-page') statusPageService;

	@tracked activeTabIndex = 0;
	@tracked currentTab;
	@tracked activeTab = {};
	@tracked showCancelDialog;

    get breadcrumbs() {
	return buildStatusPageBreadcrumbs(
		'CUSTOMIZATION',
		this.currentRouteName,
		this.intl,
		{
			workspaceId: this.currentAccount.currentWorkspaceId,
			statusPageId: this.args.model?.id,
		}
	);
  }

	constructor() {
		super(...arguments);
		// Determine if we're in the new multi-status-page route structure or old single status-page
		// Filter tabs by feature flags, then transform routes for the correct structure
		const filteredTabs = TAB_SETTINGS.filter(tab => 
			tab.flag ? this.currentAccount.hasTempFeature(tab.flag) : true
		);
		this.tabSettings = filteredTabs;
		
		// Active tab at initial load
		const activeTabIndex = this.tabSettings.findIndex(tab => tab.route === this.currentRouteName);
		if (activeTabIndex !== -1) {
			this.activeTabIndex = activeTabIndex;
			this.activeTab = this.tabSettings[activeTabIndex];
		}
	}

	@action
	onTabChange(tab, oldTab, event) {
		if (event) {
			let isModelDirty = this.args.model.hasDirtyAttributes;
			// show discard confirmation dialog if there are unsaved changes or new statuses or deleted statuses
			if (oldTab === 'custom-status-pane') {
				isModelDirty = isModelDirty || this.statusPageService.hasCustomStatusChanges;
			}
			if(isModelDirty) {
				this.currentTab = tab;
				this.showCancelDialog = true;
				return false;
			}
			else {
				// Active tab on tab change.
				this.activeTab = this.tabSettings.find((tabConfig) => tabConfig.name === tab);
				this.router.transitionTo(
					this.tabSettings.find((tabObj) => tabObj.name === tab)?.route
				);
			}
		}
	}

	@action
	onCancel() {
		this.showCancelDialog = false;
	}

	@action
	onDiscard() {
		this.showCancelDialog = false;
		this.args.model.rollbackAttributes();
		if (this.activeTab.name === 'custom-status-pane') {
			this.args.model.disruptionStatuses.forEach(status => status.rollbackAttributes());
			this.statusPageService.resetCustomStatuses();
		}
		if(this.currentTab) {
			document.querySelector(`[aria-controls="${this.currentTab}"]`)?.click();
		}
	}
}
