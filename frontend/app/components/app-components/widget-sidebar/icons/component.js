import Component from '@glimmer/component';
import { inject as service } from "@ember/service";
import { action } from '@ember/object';
import { WIDGET_ID_BY_NAME, TOOLTIP_BY_APP } from 'freshservice/constants/widgets-sidebar/common';

export default class AppComponentsWidgetSidebarIconsComponent extends Component {
	@service widgetsSidebar;
	@service nativeIntegration;
	@service currentAccount;
	
	constructor() {
		super(...arguments);
		this.args.defaultSelectedWidget && this.widgetsSidebar.initSelectedWidget(this.args.defaultSelectedWidget, this.args.widgetsSidebarId);
		this.nativeIntegration.installedApps && this.populateInstalledNativeApps();
	}

	get isListAppsFetched() {
		return this.nativeIntegration.isListAppsFetched;
	}

	get defaultWidgets() {
		return this.args.defaultWidgetIcons;
	}

	get nativeWidgets() {
		let widgets = [];
		this.widgetsSidebar.applicationWidgets.forEach((widgetId) => {
			let widgetHash = Object.assign({}, this.args.applicationWidgetIcon);
			widgetHash.id = widgetId;
			widgetHash.widgetId = WIDGET_ID_BY_NAME[widgetId];
			widgetHash.svgName = widgetId;
			widgetHash.mkpApp = false;
			widgetHash.parentWidgetId = this.args.internalWidgets?.[widgetId];
			widgetHash.widgetClass = `${widgetHash.widgetClass} ${widgetId}`;
			widgetHash.tooltipText = TOOLTIP_BY_APP[widgetId];

			widgets = [...widgets, widgetHash];
		});
		return widgets;
	}

	get mkpAppWidgets() {
		let widgets = [];
		const hasConnectorAppsFeature = this.currentAccount.hasFeature('connector_apps');
		this.widgetsSidebar.mkpWidgets.forEach((widget) => {
			if(window.CONNECTOR_APPS_IDS.includes(widget.id) && !hasConnectorAppsFeature) return;
			let widgetHash = Object.assign({}, this.args.applicationWidgetIcon);
			widgetHash.id = widget.id;
			widgetHash.widgetId = `${widget.id}MkpWidget`;
			widgetHash.svgName = widget.iconURL;
			widgetHash.widgetClass = `${widgetHash.widgetClass} ${widget.id}`;
			widgetHash.mkpApp = true;
			widgetHash.parentWidgetId = widget.parentWidgetId;
			widgetHash.tooltipText = widget.displayName;
			widgets = [...widgets, widgetHash];
		});
		return widgets;
	}

	get hasDefaultWidgets() {
		return this.args.defaultWidgetIcons.length;
	}

	get hasApps() {
		return this.nativeWidgets.length || this.mkpAppWidgets.length;
	}

	// To-Fix: This Should be moved to util component can see each native app is making this redundant API call.
	@action
	populateInstalledNativeApps() {
		let installed_apps = [];
		// Should pass module and page details to service and fetch apps based on the page we are in.
		if (this.args.nativeSidebarSupportedApps) {
			installed_apps = this.nativeIntegration.installedApps;
			installed_apps?.forEach((app) => {
				// Filter installed_apps that are applicable for sidebar widget
				this.args.nativeSidebarSupportedApps.includes(app) && this.widgetsSidebar.addtoWidgets(app);
			});
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.widgetsSidebar.resetSidebarWidgets();
	}
}
