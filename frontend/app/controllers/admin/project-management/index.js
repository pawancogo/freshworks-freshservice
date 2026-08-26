import Controller from '@ember/controller';

import { inject as service } from '@ember/service';

export default class AdminProjectManagementIndexController extends Controller {

  @service intl;
	@service router;
	@service('project') pmService;

	get currentRouteHeader() {
		let header = this.pmService.projectAdminRouteHeaders[this.router.currentURL];
		return header || this.intl.t('fs.project_management.title');
	}


}
