import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class WsIndexRoute extends Route {
	@service currentUser;
	@service currentAccount;
	@service flashMessages;

	beforeModel(transition) {
		const hasWSManagePermission = this.currentUser.isPlayGod || this.currentUser.hasAbility('manage_workspace');

		if (!(this.currentAccount.hasTempFeature('organize_workspace') || this.currentAccount.hasTempFeature('ws_configs_migration')) || !hasWSManagePermission) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			openUrl('admin_home');
		}
	}
}
