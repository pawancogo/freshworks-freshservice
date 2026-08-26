import Controller from '@ember/controller';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class AdminWorkloadManagementIndexController extends Controller {

	@tracked workloadEnabled = false;

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.workload.admin_settings.title"),
				testId: 'workload-admin-settings-title'
			}
		];
	}

	@action
	setWorkload(state) {
		this.workloadEnabled = state;
	}
}
