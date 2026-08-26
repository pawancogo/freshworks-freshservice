
import Route from '@ember/routing/route';
import { action } from '@ember/object';

export default class SetupRoute extends Route {

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	didTransition() {
		return false;
	}
}
