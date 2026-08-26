import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class MsteamsRoute extends Route{
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service fetch;
	teamsData;

	get hasAccess() {
		return this.currentUser.hasAbility('admin_tasks');
	}

	get modelFetchUrl() {
		return 'msteams';
	}

	async beforeModel(transition) {
		if(!this.hasAccess){
			transition.abort();
			this.transitionTo('index');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			return;
		}

		const response = await this.fetch.request(this.modelFetchUrl).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			openUrl('admin_home');
		});

		if(!response) {
			return;
		}
		/* eslint-disable ember/no-controller-access-in-routes */
		this.controllerFor('admin.msteams').set('model', response);
		this.transitionTo(`admin.msteams.${response.installed ? 'settings' : 'install'}`);
	}

}
