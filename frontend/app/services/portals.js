import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { jsonStringify, getFromStorage } from 'freshservice/utils/common';

export default class PostIncidentReportTemplatesService extends Service {
	@service currentUser;
	@service currentAccount;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	// Portal List page storages
	@storageFor('sessions/portals')
	portalsSessionStorage;

	/**
	 * portals list perPage key, getter/setter
	 */
	portalsPerPageKey = `portalsPerPage::${this.ACC_ID}::${this.USER_ID}`;

	// from SS
	get perPage() {
		return getFromStorage(
			this.portalsSessionStorage,
			this.portalsPerPageKey,
			{}
		);
	}

	set perPage(_value) {
		const value = jsonStringify(_value);
		this.portalsSessionStorage.set(this.portalsPerPageKey, value);
	}
}
