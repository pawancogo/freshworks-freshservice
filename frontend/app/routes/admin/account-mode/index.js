import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class AccountMode extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;

	beforeModel(transition) {
		if(!(this.currentUser.hasAbility('manage_account') && this.currentAccount.canSwitchAccountMode)) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
			return;
		}
	}
}
