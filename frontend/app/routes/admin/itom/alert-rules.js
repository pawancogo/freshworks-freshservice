import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class AlertRulesRoute extends Route {

  @service currentAccount;
	@service router;

  beforeModel(transition) {
		if (this.currentAccount.hasTempFeature('alert_automator') && !this.currentAccount.hasTempFeature('alert_rules_migration')) {
			transition.abort();
			this.router.transitionTo('admin.itom.alert-grouping');
		}
	}
}
