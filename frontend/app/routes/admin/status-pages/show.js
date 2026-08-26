import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class StatusPagesShowRoute extends Route {
	@service flashMessages;
	@service store;
	@service router;
	@service intl;

	async model(params) {
		try {
			const statusPageId = params.status_page_id;
			if (isNaN(Number(statusPageId))) {
				throw new Error('Invalid ID');
			}
			return await this.store.findRecord('status-page', statusPageId);
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			this.router.transitionTo('admin.status-pages.index');
		}
	}
}

