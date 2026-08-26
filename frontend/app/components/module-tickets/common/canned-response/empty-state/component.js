import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import * as commonUtils from 'freshservice/utils/common';
import { URLS } from 'freshservice/constants/ticket';
import ENV from 'freshservice/config/environment';
import { getPrivilegedWsId } from 'freshservice/utils/workspace';

export default class ModuleTicketsEmptyState extends Component {
	@service currentAccount;
	@service currentUser;
	
	@action
	openLegacyCannedResponseURL() {
		let permissions = (name) => this.currentUser.userData.privileged_workspaces[name] || [];
		let allowedWorkspaces = [
			...permissions('manage_tickets'),
			...permissions('manage_canned_responses')
		];
		let workspaceID = getPrivilegedWsId(+this.args.workspaceId, allowedWorkspaces);
		let url = `${ENV.workspacePath}${workspaceID}${URLS.WORKSPACE_CANNED_RESPONSES_FOLDERS}`;
		commonUtils.openUrl(url, 0, true);
	}
}
