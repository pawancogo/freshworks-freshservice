import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { openUrl } from "freshservice/utils/common";

export default class AdminPortalsRoute extends Route {
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service router;

	async beforeModel(transition) {
		if (!this.currentAccount.hasTempFeature('mee_multiple_portals_erm')) {
			transition.abort();
			openUrl('itil/portals');
			return;
		}
		if (!this.currentUser.hasAbility('admin_tasks')) {
			transition.abort();
			this.router.transitionTo('index');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			return;
		}
	}
}