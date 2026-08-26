import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { DATA_USAGE_EMBED_URL } from 'freshservice/constants/admin/data-usage';

export default class DataUsageRoute extends Route {
	@service fetch;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service intl;

	beforeModel(transition) {
		if (
			!this.currentUser.hasAbility('admin_tasks')
		) {
			transition.abort();
			openUrl('admin_home');
			return;
		}
		if (!this.currentAccount.hasTempFeature('app_data_usage')) {
			transition.abort();
			openUrl('admin_home');
		}
	}

	model() {
		return this.fetch.request(DATA_USAGE_EMBED_URL).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			openUrl('admin_home');
		});
	}
}
