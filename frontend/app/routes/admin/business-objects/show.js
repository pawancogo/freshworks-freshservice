import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { handleNonWorkspaceRouteChange, isInvalidWsPath } from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { storageFor } from 'ember-local-storage';

export default Route.extend({
	currentAccount: service(),
	currentUser: service(),
	intl: service(),
	flashMessages: service(),
	router: service(),
	customObjectStorage: storageFor('custom-object'),

	setupController: function(controller) {
		this._super(...arguments);
		controller.set('adminRoute', ADMIN_ROUTE);
		handleNonWorkspaceRouteChange(this.router);
	},

	beforeModel(transition) {
		const forbiddenAccess = () => {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
		}

		if (isInvalidWsPath(this.currentAccount)) {
			forbiddenAccess();
			return;
		}
		// If the user is in a global workspace, check if they have access to privilege to manage custom objects
		if (this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
			// Feature check
			let hasGlobalCOFeature = !this.currentAccount.hasOrIsOldSandboxAccount;
			// Privilege check for global workspace
			let privilegedWorkspaces = this.currentUser.getPrivilegedWorkspaceIds('manage_dispatch_rules');
			let hasGlobalSettingsAccess = this.currentUser.isPlayGod || privilegedWorkspaces?.includes(GLOBAL_WORKSPACE_DISPLAY_ID);
			
			let navigatedViaLocalCO = this.customObjectStorage.get('workspaceInfo');
			// If user does not have global settings access and has not navigated via local CO, then redirect to dashboard
			if ((!hasGlobalSettingsAccess && !navigatedViaLocalCO ) || !hasGlobalCOFeature) {
				forbiddenAccess();
				return;
			}
		}
	},

	model(params, transition) {
		return this.store.findRecord('business-object', params.lego_id, { reload: true })
			.catch((error) => {
				if (error.errors.length && error.errors[0].status === '403') {
					this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
					transition.abort();
					this.transitionTo('dashboard.index');
					return;
				}
			});
	}

});
