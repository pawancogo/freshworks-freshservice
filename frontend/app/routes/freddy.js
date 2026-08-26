import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

export default class FreddyRoute extends Route {
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service('freddy.addon') freddyAddons;
	@service intl;

	beforeModel(transition) {
		const hasFreddyInsightsAccess = this.currentAccount.hasFreddyConfig('can_show_insights');

		if(!hasFreddyInsightsAccess) {
			transition.abort();
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			/**
			 * NOTE: Currently all previlege failures are falling back to dashboard.index
			 * If freddy ai is enabled for all account and users, this will be the first module in rail nav for all users
			 * the fallback logic had to be updated as such
			 *
			 * The current redirection flow is
			 * Freddy Failure -> Ember App Index ('/a/') -> Dashboard Index ('/a/dashboard')
			 */
			this.transitionTo('index');
			return;
		}

		this.freddyAddons.logMetricsApi.perform({ path: '/freddy_page/button_clicked' });

		if(transition?.from) {
			setModuleTab(transition.targetName);
		}
	}
}
