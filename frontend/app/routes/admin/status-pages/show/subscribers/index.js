import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { navigateToReactRoute } from 'freshservice/utils/routes';

export default class StatusPagesShowSubscriberIndex extends Route {
	@service currentAccount;

	get workspaceId() {
		return Number(window.location.pathname.match(/\/ws\/(\d+)/)?.[1]);
	}

	beforeModel(transition) {
		if (this.currentAccount.hasTempFeature('itom_sp_asm')) {
			const statusPageId = this.modelFor('admin.status-pages.show').id;
			navigateToReactRoute(`/ws/${this.workspaceId}/admin/status-pages/${statusPageId}/subscribers`);
			transition.abort();
			return;
		}
	}

	model() {
		return this.modelFor('admin.status-pages.show');
	}
}
