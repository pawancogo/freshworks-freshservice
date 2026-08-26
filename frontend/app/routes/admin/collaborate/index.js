import Route from '@ember/routing/route';
import { openUrl } from 'freshservice/utils/common';
import { ADMIN_CONFIG_URL } from 'freshservice/constants/collaboration';
import { inject as service } from '@ember/service';

export default class AdminCollaborate extends Route {
	@service fetch;
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		if (!this.currentUser.hasAbility('admin_tasks')) {
			transition.abort();
			openUrl('admin_home');
		}
	}

	model() {
		return this.fetch.request(ADMIN_CONFIG_URL);
	}
}