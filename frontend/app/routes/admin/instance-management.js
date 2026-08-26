import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { handleNonWorkspaceRouteChange, isInvalidWsPath } from 'freshservice/utils/workspace';
import { openUrl } from 'freshservice/utils/common';

export default class InstanceManagementRoute extends Route {
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service router;

	setupController(controller) {
		controller.set('adminRoute', ADMIN_ROUTE);
		handleNonWorkspaceRouteChange(this.router);
	}

	beforeModel(transition) {
		if (isInvalidWsPath(this.currentAccount) ||
			!this.currentAccount.hasFeature('instance_management') ||
			!(this.currentUser.hasAbility('manage_agents') || this.currentUser.hasAbility('manage_workspace'))) {
			transition.abort();
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			openUrl(`ws/${this.currentAccount.currentWorkspaceId}/admin/home`);
		}
	}
}
