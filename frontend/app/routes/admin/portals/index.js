import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { DEFAULT_PORTAL_LIST_PER_PAGE } from 'freshservice/constants/admin/portal';

export default class AdminPortalsIndexRoute extends Route {
	@service store;
	@service portals;
	@service flashMessages;
	@service intl;

	async model() {
		return await this.store.query('portal', {
			page: 1,
			per_page: this.portals.perPage || DEFAULT_PORTAL_LIST_PER_PAGE
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}
}