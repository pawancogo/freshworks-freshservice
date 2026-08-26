import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class DkimIndexRoute extends Route {
	@service flashMessages;
	@service currentUser;

	beforeModel(transition) {
		// Ability check for the index route
		if (!this.currentUser.hasAbility('manage_email_settings')) {

			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo('dashboard.index')
			return;
		}
	}
}
