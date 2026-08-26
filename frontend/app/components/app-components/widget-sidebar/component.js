import Component from '@glimmer/component';
import BrowserUtils from 'freshservice/utils/browser-utils';
import { inject as service } from '@ember/service';

import { WIDGET_SIDEBAR } from 'freshservice/constants/widgets-sidebar/common';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
export default class AppComponentsWidgetSidebarComponent extends Component {
	@service currentAccount;

	widgetsSidebarId = WIDGET_SIDEBAR;

	get widgetsSidebarClass() {
		return (BrowserUtils.isCurrentBrowser('IE') || BrowserUtils.isCurrentBrowser('Edge')) ? 'custom-scroll' : '';
	}
	
	get shouldShowWidgetSidebarIcons() {
		return !this.currentAccount.workspace_level_app_installation_enabled || !MarketplaceConstants.PAGE_TYPE_REQUIRING_WORKSPACE_SELECTION.includes(this.args.page) || this.args.loadWidgetsApps;
	}
}
