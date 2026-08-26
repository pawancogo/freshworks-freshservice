
import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';
export default class CalendarWorkRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service('workload') workloadService;

	async model() {
		if (this.currentAccount.hasFeature('workload_management')) {
			// Note: This config check has to be done only when the account has workload flag, so handled the config check based on wlm feature.
			try {
				await this.workloadService.hasWorkloadConfigEnabled();
			}
			catch {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}
	}


}
