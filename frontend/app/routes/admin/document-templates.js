import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class AdminDocumentTemplatesRoute extends Route {
	@service currentAccount
	@service currentUser;

	beforeModel(transition) {
		let hasAccess = this.currentAccount.hasFeature('service_catalog') && this.currentUser.hasAbility('edit_service_catalog', this.currentAccount.currentWorkspaceId);
		if (!hasAccess) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
