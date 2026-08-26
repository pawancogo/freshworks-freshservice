import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class WsIndexRoute extends Route {
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		if (!this.currentUser.isWSPlayGod) {
			transition.abort();
			openUrl(`ws/${this.currentAccount.currentWorkspaceId}/admin/home`);
			return;
		}
	}
}
