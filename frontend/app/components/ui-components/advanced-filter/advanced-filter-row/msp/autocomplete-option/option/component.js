import Component from '@glimmer/component';
import {inject as service} from '@ember/service'
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';


class AutoCompleteOption extends Component {
	@service currentAccount;
	isGlobalWorkspace = this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID;
	workspaceName = this.getWorkspaceName();

	getWorkspaceName() {
		const option = this.args.option || {};
		if (this.isGlobalWorkspace) {
			const workspace = option.workspace || option.belongs_to_workspaces?.[0] || option.workspaces?.[0];
			if (workspace && workspace.name) {
				return workspace.name;
			}
		}
		return '';
	}
}

export default AutoCompleteOption
