import Route from '@ember/routing/route';
import { openUrl } from 'freshservice/utils/common';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';

export default class PoliciesRulesRoute extends Route {
	@service currentUser;
	@service currentAccount;

	isValidWorkspace() {
		const wsId = window.location.pathname.match(/\/ws\/(\d+)/)?.[1];
		const privilegesArr = [ 'manage_business_calendars_and_sla_policies', 'manage_dispatch_rules', 'manage_supervisor_rules', 'manage_closure_rules', 'view_assignment_policies'];
		const validWs = privilegesArr.some(privilege => {
			const privilegedWorkspaces = A(this.currentUser.getPrivilegedWorkspaces(privilege, true));
			return privilegedWorkspaces.findBy( "id" , wsId)
		});
		return validWs;
	}

	beforeModel(transition) {
		if (!(this.currentAccount.hasTempFeature('itsm_policy_grouping') && this.isValidWorkspace())) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
