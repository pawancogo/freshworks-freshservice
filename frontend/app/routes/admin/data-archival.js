import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { ARCHIVAL_URL, DEFAULT_TICKET_ARCHIVE_OPTION } from 'freshservice/constants/admin/data-archival';

export default class DataArchivalRoute extends Route {
	@service fetch;
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		if (
			!this.currentUser.hasAbility('admin_tasks')
		) {
			transition.abort();
			openUrl('admin_home');
		}
	}

	model() {
		return this.fetch.request(ARCHIVAL_URL).catch(() => {
			return {
				archive_ticket_after: DEFAULT_TICKET_ARCHIVE_OPTION
			}
		});
	}
}
