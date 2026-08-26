import { inject as service } from '@ember/service';
import { MSP_CLIENT_ID } from 'freshservice/constants/clients/common';
import SlackRoute from 'freshservice/routes/admin/slack';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPSlackRoute extends SlackRoute {
	@service currentAccount;
	@service currentUser;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get modelFetchUrl() {
		return `slack?workspace_id=${this.currentAccount.currentWorkspaceId}`
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get hasAccess() {
		return this.currentUser.hasAbility('admin_tasks') && this.currentAccount.currentWorkspaceId === MSP_CLIENT_ID;
	}
}
