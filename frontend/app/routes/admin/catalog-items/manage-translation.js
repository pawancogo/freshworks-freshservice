import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { A } from '@ember/array';

export default class ManageTranslationsRoute extends Route {
	@service currentUser;

	beforeModel(transition) {
		const wsId = window.location.pathname.match(/\/ws\/(\d+)/)?.[1];
		const privilegedWorkspaces = A(this.currentUser.getPrivilegedWorkspaces('edit_service_catalog'));
		const canAccess = privilegedWorkspaces.findBy( "id" ,wsId);
		if (!canAccess) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
