import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class Hasabilities extends Helper {
	@service currentUser;

	compute([privilege, workspaceId]) {
		let hasAbilities;
		privilege = (typeof privilege) == "string" ? [privilege] : privilege;
		hasAbilities = this.currentUser.hasAbilities(privilege, workspaceId);
		return hasAbilities
	}
}
