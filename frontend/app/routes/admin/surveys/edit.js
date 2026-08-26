import Route from '@ember/routing/route';
import { inject as service } from '@ember/service'

export default class SurveyEditRoute extends Route {
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	model(params) {
		return params;
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('surveyId', null);
			controller.set('triggerTabVisible', false);
			controller.set('nestedBreadCrumbName', null);

			this.store.unloadAll('survey-trigger');
			this.store.unloadAll('survey');
		}
	}
}
