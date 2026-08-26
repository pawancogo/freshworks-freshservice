import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';

import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class ClientsIndexRoute extends Route {
	@service router;
	@service('clients') clientsService;
	@service flashMessages;
	@service intl;

	beforeModel(transition) {
		if(transition?.targetName === 'clients.index') {
			this.router.transitionTo(EMBER_ROUTES.clients.index.name, {
				queryParams: transition?.to?.queryParams,
			});
		}
		if(!this.clientsService.canViewClients) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
		}

		return;
	}
}
