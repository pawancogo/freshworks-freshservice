import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';



export default class WorkloadManagementRoute extends Route {
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;

	beforeModel(transition) {
		// The route can only be visited if the user has play god privilege and the plan should either be pro or enterprise.
		// TODO: to change it as the primary feature check instead of the plan check once we enable the primary feature.
		if (!(this.currentAccount.hasFeature('workload_management') && this.workloadService.hasWorkloadAdminAccess())) {
			transition.abort();
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			openUrl('admin_home');
		}
	}

	async model() {
		try {
			let settingsResponse = await this.workloadService.hasWorkloadConfigEnabled();
			return settingsResponse;
		}
		catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}
	
	setupController(controller, model) {
		super.setupController(controller, model);
		controller.setWorkload(model.enabled);
	}
}