import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import translatePaths from 'freshservice/utils/translate-path-value';
import { EXTERNAL_AUTH_MODES } from 'freshservice/constants/app-components/login-policy';

/**
 * @description This component is used to render Login policy section
 * @param statusPage<Object> status-page model
 * Ex:
 * <Admin::StatusPage::SecuritySettings::LoginPolicy
 * 	@statusPage={{@model}}
 * />
 */
export default class AdminStatusPageSecuritySettingsLoginPolicyComponent extends Component {
	@service intl;
	@service currentAccount;

	externalAuthModes;

	constructor() {
		super(...arguments);
		this.externalAuthModes = translatePaths(EXTERNAL_AUTH_MODES, this.intl);
	}

	get showExternalLoginPolicy() {
		const isAsmFeatureEnabled = this.currentAccount.hasTempFeature('itom_sp_asm');
		const isRestrictedToInternalUsers = this.args.statusPage.settings.get('restrict_to_internal_users');

		return !isAsmFeatureEnabled || !isRestrictedToInternalUsers;
	}

}
