import Route from '@ember/routing/route';
import AppBootRouteMixin from 'freshrelease-platform/mixins/route/boot';
import { inject as service } from '@ember/service';
export default class ProjectsBootRoute extends Route.extend(AppBootRouteMixin) {
	@service store;

	beforeModel(transition) {
		// account suspension check
		if(this.currentAccount.isSuspended()) {
			transition.abort();
			// leveraged adapter method to avoid code duplication and redirection
			this.store.adapterFor('application').whenAccountIsSuspended();
		}

		// Feature check
		if (!this.currentAccount.hasFeature('fr_project') ||
			!(this.currentUser.hasAbility('view_projects') ||
				this.currentUser.hasAbility('manage_all_projects') ||
				this.currentUser.hasAbility('work_on_projects') ||
				this.currentUser.hasAbility('manage_own_projects'))
		) {
			this.transitionTo('projects.not_found');
		}

		let frAccount = this.currentAccount.installedApps.freshrelease;

		this.frPlatform["account"] = {id: frAccount.fr_account_id, name: frAccount.domain};
		this.frPlatform["user"] = {id: this.currentUser.userId, name: this.currentUser.userName};
	}

	afterModel(model) {
		// TODO [CLEANUP_CLASSIC_UI]: Remove the flag check when classic UI is sunset
		if(window.mode === 'modern-ui'){
			model.frUrlSlug += `&uiMode=modern&dewStylesPath=${this.currentAccount.dewStylesPath}`;
		}
	}
}
