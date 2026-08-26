import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class LeaderboardAgentsRoute extends Route {
	@service fetch;
	@service intl;
	@service workspaces;

	async model(params) {
		this.workspace_id = params.workspace_id || 
			this.workspaces.primaryWorkspace?.id;	// handling default case when page refresh and url direct enter

		return this.fetch.request('tickets/fetch_drop_down_values?assign=agent_group').then((response) => {
			return this.constructGroupChoices(response);
		});
	}

	constructGroupChoices(response) {
		const allAgents = {
			name: -1,
			value: this.intl.t('fs.common.all_agents')
		};
		if (!response.groups) {
			return [ allAgents ];
		}
		const groups = (this.workspace_id ? response.groups.filter(group => group.workspace_id === +this.workspace_id) : response.groups).map(group => {
			return {
				name: group.id,
				value: group.name
			}
		});
		groups.unshift(allAgents);
		return groups;
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('workspace_id', this.workspace_id);
	}

	@action
	updateParams(params) {
		this.transitionTo(params);
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('group_id', null);
		}
	}
}
