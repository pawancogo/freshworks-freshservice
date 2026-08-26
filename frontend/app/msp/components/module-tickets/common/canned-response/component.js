import ModuleTicketsCommonCannedResponseComponent from "freshservice/components/module-tickets/common/canned-response/component";
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspModuleTicketsCommonCannedResponseComponent extends ModuleTicketsCommonCannedResponseComponent {
    @extendForMSP(EXTENSION_TYPE.CHILD)
    get workspaceId() {
		const folderWorkspaceId = this.model.cannedResponseFolder?.workspaceId;
        if(folderWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
            return this.args.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
        }
		return folderWorkspaceId || this.args.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
	}
}