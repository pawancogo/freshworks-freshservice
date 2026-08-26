import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class DayPassRoute extends Route {
	@service currentAccount;
	@service currentUser;

	beforeModel(transition) {
		if(!this.currentUser.hasAbility('manage_account')){
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
		}
	}
}
