import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/embeds/tabs';
import SIDE_BAR from 'freshservice/constants/admin/status-page/embeds/side-bar';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';

export default class AdminStatusPageEmbedsComponent extends Component {
	sidebar = SIDE_BAR;

	@reads('router.currentRoute.name') currentRouteName;

	@service router;
	@service intl;
	@service currentAccount;
	@tracked activeTabIndex = 0;
	@tracked currentTab;

	constructor() {
		super(...arguments);
		this.activeTabIndex = this.tabSettings.findIndex(
			(tab) => tab.route === this.currentRouteName
		);
	}

	get tabSettings() {
		return TAB_SETTINGS;
	}
	
	get statusPageId() {
		return this.router.currentRoute?.attributes?.id;
	}

	get breadcrumbs() {
			return buildStatusPageBreadcrumbs('EMBEDS', this.currentRouteName, this.intl, {
				workspaceId: this.currentAccount.currentWorkspaceId,
				...(this.statusPageId && {
					statusPageId: this.statusPageId
				})
			});
	}

	@action
	onTabChange(tab) {
		this.router.transitionTo(
			this.tabSettings.find((tabObj) => tabObj.name === tab)?.route
		);
	}
}
