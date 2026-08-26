import ModuleTicketsDetailsSidebarComponent from 'freshservice/components/module-tickets/details/sidebar/component';
import { inject as service } from "@ember/service";

import { DEFAULT_WIDGET_ICONS } from 'freshservice/constants/widgets-sidebar/tickets/details';
import { replaceWithMspTimeEntryWidget } from 'freshservice/msp/constants/common/time-entries';


export default class MSPModuleTicketDetailsSidebar extends ModuleTicketsDetailsSidebarComponent {
	@service('msp.time-entries') mspTimeEntries;

	get allWidgets() {
		return replaceWithMspTimeEntryWidget(DEFAULT_WIDGET_ICONS, this.module);
	}
}
