import Route from '@ember/routing/route';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class AssociateAssetRoute extends Route {
	@service flashMessages;
	@service currentAccount;

	queryParams = {
		isLoaner: { refreshModel: true },
		entityId: { refreshModel: true },
		moduleName: { refreshModel: true },
		assetTypeId: { refreshModel: true },
		requesterId: { refreshModel: true }
	};

	@action
	refreshRoute() {
		this.refresh();
	}

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	willTransition() {
		return false;
	}

	@action
	didTransition() {
		return false;
	}

	@action
	error() {
		return false;
	}
}
