import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class NewRoute extends Route {
	@service store;
	@service("alerts") alertsService;

	model(params) {
		return this.store.createRecord("alertRule", params);
	}

}
