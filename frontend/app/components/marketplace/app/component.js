import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { action } from '@ember/object';
import { run } from '@ember/runloop';

import { scrollToAccordionContainer } from 'freshservice/utils/common';
export default class MarketplaceApp extends Component {
	@reads('args.app') app;
	@reads('args.placeholder') placeholder;
	@reads('args.workspaceId') workspaceId;

	@service widgetsSidebar;
	@service marketplaceAdapter;
	@service marketplaceAppsFilter;

	scrollToContainer = scrollToAccordionContainer;

	constructor() {
		super(...arguments);
		let app = this.app;

		if (this.isBackgroundLocationApp
			|| MarketplaceConstants.DEFAULT_APPS.includes(app.displayName)) {	// For default apps we activate app to initialize interface methods
			let elem = app.element;
			elem.addEventListener('load', this.addListenerToApp);
		}
		if (MarketplaceConstants.SIDEBAR_LOCATIONS.includes(this.placeholder) && !this.skipSidebarSetup) {
			this.setupSidebar(app);
		}
	}

	get skipSidebarSetup() {
		return this.args.skipSidebarSetup ?? false;
	}

	get addListenerToApp() {
		return this.activateApp(this.app);
	}

	get isForeGroundLocationApp() {
		return MarketplaceConstants.FOREGROUND_LOCATIONS.includes(this.placeholder);
	}

	get isBackgroundLocationApp() {
		return MarketplaceConstants.BACKGROUND_LOCATIONS.includes(this.placeholder);
	}

	get isIconOnlyLocationApp() {
		return MarketplaceConstants.ICON_ONLY_LOCATIONS.includes(this.placeholder);
	}

	get ticketTopNavApp() {
		return this.args.placeholder === 'ticket_top_navigation';
	}

	get ticketTopNavAppCount() {
		return this.marketplaceAppsFilter.getTicketTopNavAppsInfo(
			this.marketplaceAdapter.ticketTopNavAppList,
			this.workspaceId
		).count;
	}

	get showTopNavAppsInMoreDD() {
		return this.ticketTopNavApp && (this.ticketTopNavAppCount > MarketplaceConstants.MAX_TOP_NAV_APPS_COUNT);
	}

	get topNavOrEditorAppClsName() {
		return this.showTopNavAppsInMoreDD ? ' btn-list-item bulk-action-btn basic-dropdown-item' : ' btn mkp-iframe-btn';
	}

	get openByDefault() {
		return this.isForeGroundLocationApp && this.app && this.args.openByDefault === true;
	}

	@action
	activateIfOpenByDefault() {
		if (this.openByDefault) {
			this.activateApp(this.app);
		}
	}

	@action
	activateApp(app) {
		let marketplaceApp = app;
		if (marketplaceApp && (!marketplaceApp.activated || this.isIconOnlyLocationApp)) {
			marketplaceApp.trigger({ type: 'app.activated' });
			marketplaceApp.activated = true;

			// propertiesLoaded event is supported only for ticket property form
			if (this.args.page === 'ticket') {
				// run later is needed here to ensure that propertiesLoaded event is registered in app side before its fired here after app activated
				run.later(() => {
					this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page]["propertiesLoaded"], data: {} });
				}, 2000)
			}
		}
	}

	@action
	setupSidebar(app) {
		if (MarketplaceConstants.PARENT_SIDEBAR_LOCATIONS.includes(this.placeholder)) {
			// Add parentWidgetId for open and scroll to parent
			app.parentWidgetId = MarketplaceConstants.PARENT_LOCATION[this.placeholder];
			this.widgetsSidebar.addtoWidgets(app, true);
		} else {
			this.widgetsSidebar.addtoWidgets(app, true);
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		let app = this.args.app
		if (app) {
			app.trigger({ type: 'app.deactivated' });
			app.element.removeEventListener('load', this.addEventListener);
		}
	}
}
