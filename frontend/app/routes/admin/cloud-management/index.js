import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class CloudManagementRoute extends Route {
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		if ( 
			!this.currentAccount.hasFeature('cmdb') ||
			!this.currentUser.hasAbility('manage_configuration_settings') ||
			!this.currentUser.hasAbility('admin_tasks')
		) {
			transition.abort();
			openUrl('admin_home');
		}
	}
}
