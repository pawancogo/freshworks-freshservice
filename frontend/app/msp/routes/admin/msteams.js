import { inject as service } from '@ember/service';
import MsteamsRoute from "freshservice/routes/admin/msteams";
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';


export default class MSPMsteamsRoute extends MsteamsRoute {
	@service currentAccount;

	get hasAccess() {
		return this.currentUser.hasAbility('admin_tasks')
			&& this.currentAccount.currentWorkspaceId === MSP_CLIENT_ID;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get modelFetchUrl() {
		return `msteams?workspace_id=${this.currentAccount.currentWorkspaceId}`
	}

}
