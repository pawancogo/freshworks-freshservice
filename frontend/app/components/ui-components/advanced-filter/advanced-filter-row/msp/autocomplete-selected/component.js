import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

class AutoCompleteSelected extends Component {
	@service intl;
	@service currentAccount;

	clientDeactivatedTooltip = this.intl.t('fs.common.client_deactivated');
	isGlobalWorkspace = this.getIsGlobalWorkspace();
	hasAdditionalInfo = this.getHasAdditionalInfo();
	additionalInfo = this.getAdditionalInfo();
	clientDeactivated = this.getClientDeactivated();

	getIsGlobalWorkspace() {
		const option = this.args.option || {};
		const workspaceId = option.surveyWorkspaceId || this.currentAccount.currentWorkspaceId;
		return +workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID
	}

	getHasAdditionalInfo() {
		const option = this.args.option || {};
		const workspaceObj = option.workspace || option.belongs_to_workspaces?.[0] || option.workspaces?.[0];
		return option.email || option.phone || (this.isGlobalWorkspace && workspaceObj?.name);
	}

	getAdditionalInfo() {
		const option = this.args.option || {};
		if (option.email || option.phone)
			return `<${option.email || option.phone}>`;
		else{
			const workspace = option.workspace || option.belongs_to_workspaces?.[0] || option.workspaces?.[0];
			return `(${workspace?.name})`;
		}
	}

	getClientDeactivated() {
		const option = this.args.option || {};
		const workspaceObj = option.workspace || option.belongs_to_workspaces?.[0] || option.workspaces?.[0];
		const workspace = option.isWorkspaceField ? option : workspaceObj;
		return workspace?.state === 'inactive';
	}
}

export default AutoCompleteSelected;
