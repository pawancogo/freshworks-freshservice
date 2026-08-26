import Component from '@glimmer/component';
import { FIREHYDRANT, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';

/**
 * Renders the FireHydrant marketplace app when @fireHydrantApp is set; shows loading while @loadingFireHydrantApp.
 * @placeholder and @page are required for Marketplace::App (sidebar behaviour, events).
 */
export default class ModuleTicketsDetailsFirehydrantWidgetComponent extends Component {
	get fireHydrantWidgetId() {
		return WIDGET_ID_BY_NAME[FIREHYDRANT];
	}
}
