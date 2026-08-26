import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { A as emberArray } from '@ember/array';

export default class EditRoute extends Route {
	
	@service store;
	@service flashMessages;
	@service intl;
	@service currentUser;
	@service workspaces;

	model(params) {
		const hasPrivilegeToWS = this.currentUser.hasAbility('manage_workspace', params.workspace_id) || this.currentUser.hasAbility('view_agents', params.workspace_id);
		const workspaces = hasPrivilegeToWS ? emberArray(this.workspaces.allWorkspaces) : emberArray([]);
		const workspaceModal = workspaces.findBy('id', params.workspace_id);
		return workspaceModal;
	}

	afterModel(model, transition) {
		if (!model) {
			transition.abort();
			this.transitionTo('admin.workspaces.index');
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		}
	}
}
