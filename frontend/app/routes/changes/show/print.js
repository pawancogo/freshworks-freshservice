import Route from '@ember/routing/route';
import { action } from '@ember/object';

import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

import { openUrl } from 'freshservice/utils/common';

export default class ChangesShowPrintRoute extends Route {
	@service permissionManager;

	get changesModel() {
		return this.modelFor('changes.show');
	}

	model(params, transition) {
		const permissions = this.permissionManager
			.getManager(MODULE_CONFIG.module)
			.computePermissions({ model: this.changesModel, page: 'details'});

		const isInvalidEntity = !permissions.canView || this.changesModel.deleted;

		if(isInvalidEntity) {
			const displayId = this.changesModel.displayId;
			transition.abort();
			openUrl('a/changes', displayId);
		} else {
			return this.changesModel;
		}
	}

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	didTransition() {
		return false;
	}

}
