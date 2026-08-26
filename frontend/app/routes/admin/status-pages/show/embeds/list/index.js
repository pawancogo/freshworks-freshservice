import Route from '@ember/routing/route';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';

export default class StatusPagesShowEmbedsListIndex extends Route {
	beforeModel(transition) {
		transition.abort();
		this.transitionTo(STATUS_PAGES_ROUTES.BADGES);
	}
}
