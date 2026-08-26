import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { SUBSCRIBER_FORM_TYPES } from 'freshservice/constants/admin/status-page/subscriber';

export default class StatusPagesShowSubscribersTypeNewRoute extends Route {
	@service store;

	model() {
		const { type, subscriberRecordModelName } = this.modelFor('admin.status-pages.show.subscribers.type');

		// For individual subscriber added as stakeholder we need to set this to true.
		// subscriberFormRouteType is used to determine the type(individual or group) of subscriber in the subscriber form component.
		return this.store.createRecord(subscriberRecordModelName, {
			subscriberFormRouteType: type,
			isStakeholder: type === SUBSCRIBER_FORM_TYPES.STAKEHOLDER,
		});
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('statusPage', this.modelFor('admin.status-pages.show'));
	}

	deactivate() {
		super.deactivate(...arguments);
		const model = this.modelFor('admin.status-pages.show.subscribers.type.new');
		if (model?.isNew) {
			this.store.unloadRecord(model);
		}
	}
}
