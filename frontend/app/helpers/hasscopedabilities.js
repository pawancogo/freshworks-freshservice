import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class Hasscopedabilities extends Helper {
	@service currentUser;

	compute([privilege, model]) {
		let isAllowed;
		privilege = (typeof privilege) == "string" ? [privilege] : privilege

		isAllowed = this.currentUser.hasScopedAbilities(privilege, model);
		
		return isAllowed;
	}
}
