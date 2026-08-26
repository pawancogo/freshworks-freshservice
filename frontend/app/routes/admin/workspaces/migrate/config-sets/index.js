import WsIndexRoute from 'freshservice/routes/admin/workspaces/migrate/index';
import { inject as service } from '@ember/service';
import {openUrl} from "freshservice/utils/common";

export default class ConfigSetsIndexRoute extends WsIndexRoute {
	@service currentUser;
	@service flashMessages;
	@service workspaces;

	beforeModel(transition) {
		const hasWSManagePermission = this.currentUser.isPlayGod || this.currentUser.hasAbility('manage_workspace', this.workspaces.primaryWorkspace.id);
        const privilegedWorkspaces = this.currentUser.getPrivilegedWorkspaceIds('manage_workspace');
		if (!hasWSManagePermission) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			if(privilegedWorkspaces && privilegedWorkspaces.length > 0) {
				openUrl(`a/admin/workspaces/migrate`);
			}
			else{
				openUrl('admin_home');
			}
		}
	}
}

