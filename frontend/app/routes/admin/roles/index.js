import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class RolesRoute extends Route {
	@service currentAccount
	@service store;
}
