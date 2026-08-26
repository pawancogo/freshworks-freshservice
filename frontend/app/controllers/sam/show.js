import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import Controller from '@ember/controller';
import { USER_VIEW_USAGE_PERCENTAGE } from 'freshservice/constants/sam/sam-constants';

export default class ShowController extends Controller {
	@service router;

	@action
	fetchdata() {
		this.get('model.sam').getAllInstallations().then((data) => {
			this.set('installations', data.installations);
		});
	}

	@action
	refresh() {
		return this.send('refreshCurrentModel');
	}

	overridedFilterPropOnUsageView(filter, viewName) {
		const userViewUsageProp = USER_VIEW_USAGE_PERCENTAGE[viewName];
		if ( !filter || filter === 'all' || !userViewUsageProp ) {
			return false;
		}
		filter = filter instanceof Array ? filter : JSON.parse(filter);
		if ( filter.length > 1 ) {
			return true;
		}
		const {operator, value} = filter[0];
		return userViewUsageProp.operator != operator || userViewUsageProp.value != value;
	}

	@action
	routeToUserWithParams(queryParams) {
		const {filter, view_name} = queryParams;
		if ( this.overridedFilterPropOnUsageView(filter, view_name) ) {
			queryParams.view_override = true;
		} else {
			queryParams.view_override = null;
		}
		this.router.transitionTo("sam.show.application-user", { queryParams });
	}
}