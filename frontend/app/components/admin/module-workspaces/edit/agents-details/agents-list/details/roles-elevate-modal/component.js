import Component from '@glimmer/component';
import { inject as service } from "@ember/service";

import { FR_PROJECTS_PRIVILEGES } from 'freshservice/constants/admin/roles/common';

export default class AgentDetailsRolesElevateModalComponent extends Component {
	@service currentAccount;

	frProjectPrivileges = FR_PROJECTS_PRIVILEGES;
	isNewGenProjectMgmt = this.currentAccount.hasFeature('fr_project');
}
