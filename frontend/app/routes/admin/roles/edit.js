import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class EditRoleRoute extends Route {
	@service currentAccount;

	model(params) {
		return this.store.findRecord('role', params.role_id);
	}
}
