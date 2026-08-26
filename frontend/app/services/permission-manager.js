import Service from '@ember/service';

import { getOwner } from '@ember/application';

export default class PermissionManagerService extends Service {
	getManager(module) {
		return getOwner(this).lookup(`service:permission-manager/module-${module}`);
	}
}
