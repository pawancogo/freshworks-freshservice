import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class StatusPagesShowSubscribersTypeEditRoute extends Route {
	@service store;
	@service router;
	@service flashMessages;
	@service intl;
	async model(params) {
		const { subscriberRecordModelName } = this.modelFor('admin.status-pages.show.subscribers.type');
		const statusPageId = this.modelFor('admin.status-pages.show')?.id;
		try {
			return await this.store.findRecord(subscriberRecordModelName, params.id, {
				reload: true,
				adapterOptions: { statusPageId }
			});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			return this.router.transitionTo('admin.status-pages.show.subscribers', statusPageId);
		}
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('statusPage', this.modelFor('admin.status-pages.show'));
	}
}
