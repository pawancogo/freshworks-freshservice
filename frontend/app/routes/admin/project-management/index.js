import Route from "@ember/routing/route";
import { inject as service } from "@ember/service";
import { openUrl } from "freshservice/utils/common";
import ProjectManagementBaseRouteMixin from "freshrelease-platform/mixins/base-route";

export default class ProjectManagementRoute extends Route.extend(ProjectManagementBaseRouteMixin) {
	@service flashMessages;
	@service('project') pmService;
	@service store;
	@service currentAccount;
	moduleRoutePath = 'admin/project-management';

	beforeModel(transition) {
		let { path } = this.paramsFor('admin.project-management.index');

		// account suspension check
		if(this.currentAccount.isSuspended()) {
			transition.abort();
			// leveraged adapter method to avoid code duplication and redirection
			this.store.adapterFor('application').whenAccountIsSuspended();
		}

		if (!this.currentUser.hasAbility('manage_all_projects') || !this.pmService.isValidAdminSettingRoute(path)) {
			transition.abort();
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			openUrl('admin_home');
		}
		let frAccount = this.currentAccount.installedApps.freshrelease;

		this.frPlatform["account"] = { id: frAccount.fr_account_id, name: frAccount.domain };
		this.frPlatform["user"] = { id: this.currentUser.userId, name: this.currentUser.userName };
	}

	afterModel(model) {
		// TODO [CLEANUP_CLASSIC_UI]: Remove the flag check when classic UI is sunset
		if(window.mode === 'modern-ui'){
			model.frUrlSlug += `&uiMode=modern&dewStylesPath=${this.currentAccount.dewStylesPath}`;
		}
	}
}
