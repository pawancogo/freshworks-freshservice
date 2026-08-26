import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';

import RedirectActions from 'freshservice/constants/redirect-actions';

export default class RedirectRoute extends Route {
	@service intl;
	@service fetch;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	defaultRedirect() {
		return this.transitionTo('dashboard');
	}

	beforeModel() {
		let params = this.paramsFor('redirect');

		try {
			if(params?.data) {
				let data = JSON.parse(params.data);

				if(!data.action) return this.defaultRedirect();

				let options = {
					data,
					intl: this.intl,
					fetch: this.fetch,
					currentUser: this.currentUser,
					flashMessages: this.flashMessages,
					currentAccount: this.currentAccount
				}

				return RedirectActions[data.action](options);
			}
		} catch {
			return this.defaultRedirect();
		}		
	}
}