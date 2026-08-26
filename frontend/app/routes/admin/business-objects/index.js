import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { BO_SOLUTION_ARTICLE_LINK } from 'freshservice/constants/business-object-constants';
import { handleNonWorkspaceRouteChange, isInvalidWsPath } from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

export default Route.extend({
	currentAccount: service(),
	currentUser: service(),
	flashMessages: service(),
	intl: service(),
	router: service(),
	fetch: service(),

	setupController: function(controller) {
		this._super(...arguments);
		controller.set('adminRoute', ADMIN_ROUTE);
		controller.set('boArticleLink', BO_SOLUTION_ARTICLE_LINK);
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
		// If the user is in a global workspace, check if they have access to global settings
		if (this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
			// Feature check
			let hasGlobalCOFeature = !this.currentAccount.hasOrIsOldSandboxAccount;
			// Privilege check for global workspace
			let privilegedWorkspaces = this.currentUser.getPrivilegedWorkspaceIds('manage_dispatch_rules');
			let hasGlobalSettingsAccess = this.currentUser.isPlayGod || privilegedWorkspaces?.includes(GLOBAL_WORKSPACE_DISPLAY_ID);

			if (!hasGlobalSettingsAccess || !hasGlobalCOFeature) {
				forbiddenAccess();
				return;
			}
		}
	},

	async model(params, transition) {
		let hasGlobalCOFeature = !this.currentAccount.hasOrIsOldSandboxAccount;
		if (this.currentAccount.currentWorkspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID && hasGlobalCOFeature) {
			const metaUrl = `${workspaceUrlPrefix()}/custom_objects/meta`;
			try {
				return await this.fetch.request(metaUrl);
			} catch {
				this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
				transition.abort();
				this.transitionTo('dashboard.index');
			}
		}
	}
});
