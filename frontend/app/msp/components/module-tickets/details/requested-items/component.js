import ModuleTicketsDetailsRequestedItemsComponent from 'freshservice/components/module-tickets/details/requested-items/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPModuleTicketsDetailsRequestedItemsComponent extends ModuleTicketsDetailsRequestedItemsComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	srWorkspaceFilter = {
		workspace: this.serviceRequest?.workspaceId
	};
}
