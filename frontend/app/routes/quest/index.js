import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { FILTER_QUERY_PARAMS } from 'freshservice/constants/quest/quest-constants';

const questListUrl= 'helpdesk/quests';

export default class QuestIndexRoute extends Route {

	@service fetch;
	@service workspaces;

	queryParams = {
		filter: { refreshModel: true },
		workspace_id: { refreshModel: true }
	}

	model(params) {
		const filter = params.filter || FILTER_QUERY_PARAMS.ALL;
		const workspace_id = params.workspace_id || this.workspaces.primaryWorkspace?.id;	// handling default case when page refresh and url direct enter

		const filterParam = filter !== FILTER_QUERY_PARAMS.ALL ? `?filter=${filter}` : '';
		const workspaceParam = workspace_id ? `${filterParam ? '&' : '?'}workspace_id=${workspace_id}` : '';
		const questUrl = `${questListUrl}${filterParam}${workspaceParam}`;

		return this.fetch.request(questUrl, {
			method: 'GET'
		}).then((data) => {
			data.params = params;
			return {
				data
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});

	}

	beforeModel() {
		if (!(this.currentAccount.hasFeature('gamification') && this.currentAccount.hasFeature('gamification_enable'))) {
			this.transitionTo('dashboard');
		}
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('filter', null);
		}
	}
}
