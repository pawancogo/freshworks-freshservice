import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class InstanceManagementRoute extends Route {
	@service currentUser;

	beforeModel(transition) {
		transition.abort();
		this.transitionTo('admin.freddy-features.field-suggester');
	}
}
