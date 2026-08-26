import Route from '@ember/routing/route';
import { openUrl } from 'freshservice/utils/common';
import { inject as service } from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class TicketAssignmentPolicyNewRoute extends Route {
	@service currentUser;
	@service currentAccount;
	wsId = window.location.pathname.match(/\/ws\/(\d+)/)?.[1];

	isValidWorkspace() {
		const validWs = this.currentUser.hasAbility('create_assignment_policies', this.wsId);
		return validWs;
	}

	beforeModel(transition) {
		const isGlobalWorkspace = +this.wsId === GLOBAL_WORKSPACE_DISPLAY_ID;
		if (!this.currentAccount.hasFeature('route_iq') || !this.isValidWorkspace() || isGlobalWorkspace) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
