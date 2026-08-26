import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl} from "freshservice/utils/common";
import { action } from '@ember/object';

export default class RelationshipMapRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service fetch;

	model(params) {
		return {
			id: params.service_id
		};
	}

	redirect() {
		if(!this.currentAccount.hasFeature('service_awareness') || !this.currentAccount.hasFeature('cmdb') || !this.currentUser.hasAbility('view_ci')){
			openUrl('403.html');
		}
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
