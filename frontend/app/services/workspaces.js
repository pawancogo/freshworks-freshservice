import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { WORKSPACE_STATES, API_URLS, GLOBAL_WORKSPACE_DISPLAY_ID, TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';

export default class WorkspacesService extends Service {
	@service store;
	@service currentAccount;
	@service currentUser;
	@service fetch;

	get primaryWorkspace() {
		return this.store.peekAll('workspace').findBy('primary');
	}

	getCurrentUserWorkspaces(includeGlobal = true) {
		const workspaces = this.store.peekAll('workspace');
		return workspaces.filter(workspace => {
			return (!workspace.isGlobal || includeGlobal) && !workspace.isArchived && workspace.agentIds.some(id => id == this.currentUser.userId);
		});
	}

	async signupWorkspace(data) {
		let options = {
			method: 'POST',
			body: data
		};
		return await this.fetch.request(API_URLS.WORKSPACES_SIGNUP, options);
	}

	get allWorkspaces() {
		const allWorkspaces = this.store.peekAll('workspace').toArray();
		const workspaces = allWorkspaces.filter(ws => { return ws.state !== WORKSPACE_STATES.ARCHIVED && parseInt(ws.id) !== parseInt(GLOBAL_WORKSPACE_DISPLAY_ID) });
		return workspaces;
	}

	get activeWorkspaces() {
		const allWorkspaces = this.store.peekAll('workspace');
		return allWorkspaces.filter(ws => ws.state !== WORKSPACE_STATES.ARCHIVED);
	}

	getWorkspacePropertyById(workspaceId, propName) {
		if(workspaceId) {
			return this.store.peekRecord('workspace', workspaceId)[propName];
		} else if(this.currentAccount.isSingleWsMode) {
			return this.primaryWorkspace[propName]
		}
	}

	@action
	getWorkspaceObjectById(workspaceId) {
		return this.store.peekRecord('workspace', workspaceId);
	}

	getCurrentUserNonITWorkspaces(includeGlobal = true) {
		const workspaces = this.store.peekAll('workspace');
		return workspaces.filter(workspace => {
			return (!workspace.isGlobal || includeGlobal) && !workspace.isArchived && workspace.agentIds.some(id => id == this.currentUser.userId && workspace.templateType !== TEMPLATE_TYPES.it);
		});
	}
}
