import AssignToComponent from 'freshservice/components/ui-components/assign-to/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspAssignToComponent extends AssignToComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
    includeAllGroups = true;

    @extendForMSP(EXTENSION_TYPE.CHILD)
	includeWorkspaceSpecificGroupAgents = true;
}