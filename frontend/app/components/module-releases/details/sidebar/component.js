import Component from '@glimmer/component';
import { APPLICATION_WIDGET_ICON } from 'freshservice/constants/widgets-sidebar/common';
import { SUMMARY, WIDGET_ID_BY_NAME, DEFAULT_WIDGET_ICONS, TIME_ENTRY, NATIVE_SIDEBAR_APPS, PROPERTIES } from 'freshservice/constants/widgets-sidebar/releases/details';
import { MODULE_CONFIG } from 'freshservice/constants/releases/module-config';

export default class ModuleReleasesDetailsSidebarComponent extends Component {
	applicationWidgetIcon = APPLICATION_WIDGET_ICON;
	defaultSelectedWidget = WIDGET_ID_BY_NAME[SUMMARY];

	module = MODULE_CONFIG.module;
	page = 'details';

	get defaultWidgetIcons() {
		let allWidgets = DEFAULT_WIDGET_ICONS;
		if(this.args.isInvalidEntity) {
			allWidgets = allWidgets.filter(({ id }) => ![PROPERTIES, SUMMARY].includes(id));
		}

		if(!this.args.canViewTimeEntries) {
			allWidgets = allWidgets.filter((widget) => widget.id !== TIME_ENTRY);
		}

		return allWidgets;
	}

	get nativeSidebarSupportedApps() {
		return NATIVE_SIDEBAR_APPS;
	}
}
