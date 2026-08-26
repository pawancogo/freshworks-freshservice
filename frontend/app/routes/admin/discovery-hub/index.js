import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class DiscoveryHubRoute extends Route {
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		const hasCmdbFeature = this.currentAccount.hasFeature('cmdb'),
			abilityToPerformAdminTasks = this.currentUser.hasAbility('admin_tasks'),
			shouldAbortPage = !hasCmdbFeature || !abilityToPerformAdminTasks;
		if( shouldAbortPage ) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
