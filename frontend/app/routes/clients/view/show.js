import ModuleViewShowRoute from 'freshservice/Class/routes/module-view-show';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';

export default class ClientsShowRoute extends ModuleViewShowRoute {
	@service router;
	@service intl;
	@service('clients') clientsService;
	@service flashMessages;
	@service currentAccount;

	constructor() {
		const options = {
			module: 'client',
			moduleConfig: MODULE_CONFIG,
		};
		super(options, ...arguments);
	}

	beforeModel(transition) {
		if (!(this.clientsService.canViewClients && this.currentAccount.msp)) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
		}
	}
}
