import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

import { createSelectAllRecord } from 'freshservice/utils/modules/status-page/common';

export default class StatusPagesShowSubscriberEdit extends Route {
	@service store;
	
	beforeModel() {
		createSelectAllRecord(this.store);
	}

	async model(params) {
		const statusPageId = this.modelFor('admin.status-pages.show')?.id;
		return this.store.findRecord('subscriber', params.id, {
			reload: true,
			adapterOptions: {
				statusPageId
			}
		});
	}

}
