import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { removeActiveClassFromTopNav } from 'freshservice/utils/set-module-tab';

export default class TicketsNewRoute extends Route {
	@service currentUser;
	@service currentAccount;
	@service marketplaceAdapter;
	
	beforeModel() {
		this.marketplaceAdapter.clearMkpAdaterProperties();
		this.isEsmCloudType = this.currentAccount.isEsmCloudType;
		removeActiveClassFromTopNav();
	}
}
