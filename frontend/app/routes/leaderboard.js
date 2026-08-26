import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class LeaderboardRoute extends Route {
	@service currentAccount;
	@service flashMessages;
	@service intl;
	@service workspaces;

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('date_range', null);
		}
	}

	beforeModel(transition) {		
		this.workspace_id = transition.to.queryParams.workspace_id || 
				this.workspaces.primaryWorkspace?.id;	// handling default case when page refresh and url direct enter
		if (!(this.currentAccount.hasFeature('gamification') && this.currentAccount.hasFeature('gamification_enable'))) {
			this.transitionTo('dashboard');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
		}
		else if (transition.targetName === 'leaderboard.index') {
			this.transitionTo('leaderboard.agents');
		}
	}

	setupController(controller) {
		super.setupController(...arguments);
		controller.set('workspace_id', this.workspace_id);
	}
}
