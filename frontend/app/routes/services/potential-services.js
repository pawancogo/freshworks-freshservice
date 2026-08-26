import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
export default class ItomServicesPotentialServicesRoute extends Route {
  @service flashMessages;
  @service currentAccount;
  @service intl;

  beforeModel(transition) {
		if (!this.currentAccount.hasFeature('alert_management') || this.currentAccount.isD42Enabled) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo(EMBER_ROUTES.dashboard.index.name);
		}
  }
}