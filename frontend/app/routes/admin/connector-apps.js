import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { openUrl } from 'freshservice/utils/common';

export default class ConnectorAppsRoute extends Route {
	@service currentAccount;
	@service currentUser;

	beforeModel(transition) {
		const canNotAccessConnectorApps = !(this.currentAccount.hasFeature('connector_apps') && this.currentUser.isAgent);
		if (canNotAccessConnectorApps) {
			transition.abort();
			openUrl('admin_home');
			return;
		}
	}
}
