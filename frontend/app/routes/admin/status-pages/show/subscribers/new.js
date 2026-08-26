import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { createSelectAllRecord } from 'freshservice/utils/modules/status-page/common';

export default class StatusPagesShowSubscriberNew extends Route {
	@service store;
	
	beforeModel() {
		createSelectAllRecord(this.store);
	}

	model() {
		return this.store.createRecord('subscriber');
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('statusPage', this.modelFor('admin.status-pages.show'));
	}

}
