import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import ENV from 'freshservice/config/environment';

export default class DemoRequest extends Component {
	@service currentAccount;
	@service currentUser;
	@service dashboard;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked requestPlaced = false;
	placeRequestUrl = `${ENV.environment === 'development' ? ENV.APP.hostURL : ''}/admin/account_additional_settings/demo_email`;

	get canRequestDemo() {
		return this.currentAccount.canRequestDemo && !this.dashboard.demoRequested &&
			this.currentUser.hasAbility('view_admin') && this.currentUser.hasAbility('admin_tasks');
	}

	@action
	placeRequest() {
		this.fetch
			.request(this.placeRequestUrl, { method: 'POST' }, true)
			.then(() => {
				this.flashMessages.success(this.intl.t('user_onboarding.demo_request.requested_msg'));
				this.requestPlaced = true;
				this.dashboard.demoRequested = true;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}
}
