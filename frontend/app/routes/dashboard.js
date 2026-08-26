import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

export default class DashboardRoute extends Route {
	@service currentAccount;

	beforeModel(transition) {
		if(transition?.from) {
			setModuleTab(transition.targetName);
		}
	}
}
