import ModuleTicketsDetailsQuickActionsComponent from 'freshservice/components/module-tickets/details/quick-actions/component';
import { DEFAULT_CLIENT_ID } from 'freshservice/constants/clients/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspModuleTicketsDetailsQuickActionsComponent extends ModuleTicketsDetailsQuickActionsComponent {
	get canMoveWorkspace() {
		return !this.model.isSharedWithoutModuleAccess && !this.model.isMajorIncident && !this.bRmoveEntityWsStates.hidden
			&& !this.model.isServiceRequest && this.model.workspaceId === DEFAULT_CLIENT_ID;
	}

	// MSP does not support the "Execute Scenario" action
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get canExecuteScenario() {
		return false;
	}
}