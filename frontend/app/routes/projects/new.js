import Route from '@ember/routing/route';
import moment from 'moment';
import { inject as service } from '@ember/service';
import { PROJECT_CATEGORY } from 'freshservice/constants/app-components/project';

export default class ProjectsNewRoute extends Route {
	@service currentAccount;
	@service('project') projectService;
	@service store;

	beforeModel(transition) {
		// account suspension check
		if(this.currentAccount.isSuspended()) {
			transition.abort();
			// leveraged adapter method to avoid code duplication and redirection
			this.store.adapterFor('application').whenAccountIsSuspended();
		}

		if (!this.projectService.hasProjectCreationAccess) {
			this.transitionTo('dashboard');
		}
	}

	model(params) {
		return {
			defaultSelectedOptions: {
				'name': '',
				'startDate': moment(),
				'projectCategory': PROJECT_CATEGORY.BUSINESS,
				'publicWorkspace': '1',
				'endDate': moment().add(10, 'days')
			},
			templateId: params.templateId
		}
	}
}
