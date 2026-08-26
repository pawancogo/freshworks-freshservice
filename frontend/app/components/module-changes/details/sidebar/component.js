import Component from '@glimmer/component';

import { APPLICATION_WIDGET_ICON } from 'freshservice/constants/widgets-sidebar/common';
import { DEFAULT_WIDGETS_CONFIG, WIDGET_ID_BY_NAME, SUMMARY, NATIVE_SIDEBAR_APPS, MAINTENANCE_WINDOW, PROPERTIES, TIME_ENTRY } from 'freshservice/constants/widgets-sidebar/changes/details';

export default class ModuleChangesDetailsSidebarComponent extends Component {
	module = 'change';
	page = 'details';

	applicationWidgetIcon = APPLICATION_WIDGET_ICON;
	defaultSelectedWidget = WIDGET_ID_BY_NAME[SUMMARY];

	get defaultWidgetIcons() {
		let allWidgets = [...DEFAULT_WIDGETS_CONFIG];

		let widgetsToNotShow = [];
		
		if(!this.args.hasStatusPageFeature || this.args.maintenanceWindowFieldState?.hidden) {
			widgetsToNotShow.push(MAINTENANCE_WINDOW);
		}

		if(this.args.isInvalidEntity) {
			widgetsToNotShow.push(PROPERTIES);
		}

		if(!this.args.canViewTimeEntries) {
			widgetsToNotShow.push(TIME_ENTRY);
		}

		const mwWidget = allWidgets.find(({ id }) => id === MAINTENANCE_WINDOW);
		mwWidget && (mwWidget.customTooltipText = this.args.defaultFieldsWithCustomLabel?.change_window);
		
		allWidgets = allWidgets.filter(({ id }) => !widgetsToNotShow.includes(id));

		return allWidgets;
	}

	get nativeSidebarSupportedApps() {
		let nativeApps = NATIVE_SIDEBAR_APPS;
		return nativeApps;
	}

}
