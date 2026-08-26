import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class SlackRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service fetch;

	
	@extendForMSP(EXTENSION_TYPE.PARENT)
	get modelFetchUrl() {
		return 'slack';
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get hasAccess() {
		return this.currentUser.hasAbility('admin_tasks');
	}

	beforeModel(transition) {
		if (!this.hasAccess) {
			transition.abort();
			this.transitionTo('index');
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			return;
		}
	}

	async model() {
		try {
			const response = await this.fetch.request(this.modelFetchUrl);
			/**
			 * TODO: Need to add settings route as part of ticket: [FS-194556]
			 */
			this.transitionTo(
				`admin.slack.${response.installed ? 'settings' : 'install'}`
			);
			return response;
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			openUrl('admin_home');
		}
	}
}
