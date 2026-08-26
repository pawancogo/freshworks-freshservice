import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';

import { setModuleTab } from 'freshservice/utils/set-module-tab';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class ServicesIndexRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service('services') servicesService;

	beforeModel(transition) {
		// Feature check for the index route
		if (!this.servicesService.hasServiceAwarenessFeature || !this.currentUser.hasAbility('view_ci')) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo(EMBER_ROUTES.dashboard.index.name);
			return;
		}

		// when directly hit /a/services redirected to index page
		if (transition?.targetName === EMBER_ROUTES.services.index.name) {
			transition.targetName = EMBER_ROUTES.services.view.index.name;
			this.transitionTo(transition.targetName, { queryParams: transition?.to?.queryParams });
			return;
		} else if (transition?.targetName === EMBER_ROUTES.services.show.name) {
			return;
		}

		// Ember to ember transition set module tab
		// Handled for ember dashboard to ember list page redirection
		if(transition?.from !== null || window.selected_tab?.length === 0) {
			setModuleTab(transition.targetName);
		}
	}

}
