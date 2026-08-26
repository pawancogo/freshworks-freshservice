import WidgetLibraryComponent from 'freshservice/components/module-dashboard/widget-library/component';
import { VISIBILITY_OPTIONS_MULTI_WS, VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import { EXCLUDED_WIDGET_LIBRARY_NAMES_FOR_MSP } from 'freshservice/constants/dashboard/widget-library';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const WIDGET_LIBRARY_MAX_COUNT = 15;
export default class MspWidgetLibraryComponent extends WidgetLibraryComponent {
	get widgetLibrary() {
		const widgetLibrary = super.widgetLibrary;
        return widgetLibrary.filter(library => !EXCLUDED_WIDGET_LIBRARY_NAMES_FOR_MSP.includes(library.name));
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	includeGlobalWorkspaceInPrivilegedWorkspaces = true;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get visibilityOptions() {
		let clonedVisibilityOptions = deepCloneNestedObject(VISIBILITY_OPTIONS_MULTI_WS);
		let filteredVisibilityOptions = clonedVisibilityOptions.filter(option => option.id !== VISIBILITY_VALUE.WORKSPACE);
		return translatePaths(filteredVisibilityOptions, this.intl);
	}

	get liveWidgetsMaxCount() {
		return WIDGET_LIBRARY_MAX_COUNT;
	}
}
