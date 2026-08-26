import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { removeActiveClassFromTopNav, setModuleTab } from 'freshservice/utils/set-module-tab';

export default class CatalogRequestItems extends Route {
	@service store;
	@service infinity;
	@service flashMessages;
	@service currentUser;

	beforeModel(transition) {
		let queryParams = transition.to.queryParams;
		if (queryParams.search?.length < 2) {
			transition.abort();
			queryParams.search = null;
			this.transitionTo('catalog.request-items.index', { queryParams });
		}
		
		setModuleTab(transition.targetName);
		removeActiveClassFromTopNav();
	}

}
