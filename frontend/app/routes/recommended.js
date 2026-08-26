import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class RecommendedRoute extends Route {
	@service flashMessages;
	@service currentAccount;

	beforeModel(transition) {
		if(!(this.currentAccount.showRecommendedFeatures && this.currentAccount.subscription.account_in_trail && this.currentUser.hasAbility('admin_tasks'))) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
		}
	}
}
