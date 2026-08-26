import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';


import { openUrl} from "freshservice/utils/common";
import { WORKSPACE_TEMPLATES_LIST } from 'freshservice/constants/workspace/common';

export default class WorkspacesSetupComponent extends Component {
	@service currentAccount;
	@service workspaces;
	@service flashMessages;
	@service intl;

	@tracked showLoader = false;

	workspaceList = this.currentAccount.cloudType.name === 'ESM' ? WORKSPACE_TEMPLATES_LIST.filter(template => template.name !== 'it') : WORKSPACE_TEMPLATES_LIST;
	defaultWorkspace = this.currentAccount.cloudType.name === 'ESM' ? 'all_purpose' : 'it';

	setupWorkspace(department, skippedSelection = false) {
		this.showLoader = true;
		let data = { skip: skippedSelection, cloud_type: { msp: false, template_type: department }}
		if (department === 'it') {
			data.cloud_type.name = 'ITSM'
		} else {
			data.cloud_type.name = 'ESM'
		}
		this.workspaces.signupWorkspace(data).then(() => {
			openUrl('a/dashboard');
		}).catch(() => {
			this.showLoader = false
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		});
	}


	@action
	handleWorkspaceSelection(department){
		this.setupWorkspace(department)
	}

	@action
	handleSkipSelection() {
		this.setupWorkspace(this.defaultWorkspace, true)
	}
}
