import Route from '@ember/routing/route';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';

export default class StatusPagesShowEmbedsIndex extends Route {
	beforeModel(transition) {
		transition.abort();
		this.transitionTo(STATUS_PAGES_ROUTES.BADGES, this.modelFor('admin.status-pages.show')?.id);
	}
}
