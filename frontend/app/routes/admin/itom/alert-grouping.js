import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class AlertGroupingRoute extends Route {

  @service currentAccount;
	@service router;
	@service intl;
	@service flashMessages;

  beforeModel(transition) {
		if (!(this.currentAccount.hasTempFeature('alert_automator') && !this.currentAccount.hasTempFeature('alert_rules_migration'))) {
			transition.abort();
			this.router.transitionTo('admin.itom.alert-rules.index');
		}
		if(!this.currentAccount.hasFeature('display_alert_intelligence')) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
		}
	}
}
