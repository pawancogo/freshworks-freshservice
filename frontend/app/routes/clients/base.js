import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class BaseClientsRoute extends Route {
	@service router;
	@service intl;
	@service('clients') clientsService;
	@service flashMessages;
	@service currentAccount;

	beforeModel(transition) {
		if (!(this.clientsService.canViewClients && this.currentAccount.msp)) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
		}
	}
}
