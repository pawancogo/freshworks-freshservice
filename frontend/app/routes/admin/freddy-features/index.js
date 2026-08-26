import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { FREDDY_SUPPORTED_PLANS } from 'freshservice/constants/freddy-ai';

export default class FreddyFeaturesRoute extends Route{
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;

	beforeModel(transition) {
		const isFreddySupportedPlan = FREDDY_SUPPORTED_PLANS.includes(this.currentAccount.subscription.subscription_plan);
		const canPerformAdminTasks = this.currentUser.hasAbility('admin_tasks');
		if(!(canPerformAdminTasks && isFreddySupportedPlan)){
			transition.abort();
			this.transitionTo('dashboard.index');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
		}
	}

}
