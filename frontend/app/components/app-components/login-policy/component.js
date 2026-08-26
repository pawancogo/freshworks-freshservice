import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';

import translatePaths from 'freshservice/utils/translate-path-value';
import { AUTH_MODE_TYPES, AUTH_MODES } from 'freshservice/constants/app-components/login-policy';

export default class AppComponentsLoginPolicyComponent extends Component {
	@service fetch;
	@service intl;
	@service flashMessages;
	@service currentUser;

	@reads('args.loginPolicy') loginPolicy;

	@tracked authModes;
	@tracked orgAdmins;
	@tracked isOrgAdmin = false;

	constructor() {
		super(...arguments);

		this.fetchAuthenticationDetails.perform();
	}

	get isCustomPolicy() {
		return !!this.loginPolicy.entrypoint_id;
	}

	/**
	 * @param {Object} authentications
	 */
	setAuthModes(authentications = {}) {
		const authModesConfig = translatePaths(AUTH_MODES, this.intl);
		this.authModes = AUTH_MODE_TYPES.map((type) => {
			const opted = authentications[type];
			return { ...authModesConfig[type], opted };
		});
	}

	/**
	 * Fetches login policy authentications and org admin details
	 */
	@(task(function* () {
		let authenticationsUrl = 'admin/freshid/authentications';
		const entrypoint_id = this.loginPolicy.entrypoint_id;

		if(entrypoint_id) {
			const queryParams = new URLSearchParams({ entrypoint_id }).toString();
			authenticationsUrl = `${authenticationsUrl}?${queryParams}`;
		}
		const authenticationsPromise = this.fetch.request(authenticationsUrl);
		const orgAdminsPromise = this.fetch.request('admin/freshid/org-admins');

		try {
			const [{authentications}, {org_admins}] = yield Promise.all([authenticationsPromise, orgAdminsPromise]);
			this.setAuthModes(authentications);
			this.orgAdmins = org_admins;
			// isOrgAdmin -> true if currentUser is part of orgAdmins list
			this.isOrgAdmin = this.orgAdmins.some((orgAdmin) => orgAdmin.id === this.currentUser.userId);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

	}).drop())
	fetchAuthenticationDetails;

}
