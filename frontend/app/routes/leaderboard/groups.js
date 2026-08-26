import Route from '@ember/routing/route';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class LeaderboardAgentsRoute extends Route {
	@service workspaces;

	model(params) {
		this.workspace_id = params.workspace_id || 
			this.workspaces.primaryWorkspace?.id;	// handling default case when page refresh and url direct enter
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('workspace_id', this.workspace_id);
	}

	@action
	updateParams(params) {
		this.transitionTo(params);
	}
}
