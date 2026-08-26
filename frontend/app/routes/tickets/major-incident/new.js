import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { removeActiveClassFromTopNav } from 'freshservice/utils/set-module-tab';

export default class TicketsNewRoute extends Route {
	@service flashMessages;
	@service intl;
	@service router;
	@service currentUser;
	@service currentAccount;
	@service marketplaceAdapter;

	canPerformAction(ability) {
		return this.currentAccount.majorIncidentEnabledWorkspaces?.some((ws)=>  {
			return this.currentUser.hasAbilities([ability], ws);
		});	
	}
	
	beforeModel(transition) {
		if(!(this.currentAccount.hasFeature('major_incident') && this.canPerformAction('mi_create'))) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
			return;
		}
		this.marketplaceAdapter.clearMkpAdaterProperties();
		removeActiveClassFromTopNav();
	}
}
