import Component from '@glimmer/component';
import translatePaths from 'freshservice/utils/translate-path-value';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { ADMIN_SETTINGS } from 'freshservice/constants/workload-admin-settings';

export default class AdminWorkloadManagementFeatureEnableComponent extends Component {
	contents = ADMIN_SETTINGS.CONTENTS;
	tabMappings = ADMIN_SETTINGS.TAB_MAPPING;
	learnMore = ADMIN_SETTINGS.LINKS.SOLUTION_ARTICLE;
	videoLink = ADMIN_SETTINGS.LINKS.VIDEO_LINK

	@service intl;
	@service fetch;
	@service flashMessages;
	@service('workload') workloadService;

	@tracked isShowConfirmFeatureEnableDialogOpen = false;
	@tracked showVideo = false;
	@tracked didVideoLoad = false;

	constructor() {
		super(...arguments);
		translatePaths(ADMIN_SETTINGS, this.intl);
	}

	@task(function* () {
		try {
			yield this.workloadService.toggleWorkloadManagementFeature(true);
			this.isShowConfirmFeatureEnableDialogOpen = false;
			this.args.setWorkload(true);
			window.location.reload(true);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.workload.admin_settings.enable_error'), { timeout: 5000 });
		}
	}).restartable() enableWorkloadManagement;
}
