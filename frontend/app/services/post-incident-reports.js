import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { jsonStringify, getFromStorage } from 'freshservice/utils/common';

export default class PostIncidentReportsService extends Service {
	@service currentUser;
	@service currentAccount;
	@service store;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	// PIR module storages
	@storageFor('sessions/post-incident-reports') pirSessionStorage;

	// Added to track Opened dropdown to close when hover card opens
	listDropdown = null;

	// To close other ticket hover card while SPACE is pressed
	hoverCellCard = null;

	/**
	 * Page params preference key, getter/setter
	 */
	pageParamsPrefKey = `pirListPageParams::${this.ACC_ID}::${this.USER_ID}`;

	// from SS
	get pageParamsPref() {
		return getFromStorage(this.pirSessionStorage, this.pageParamsPrefKey, {});
	}

	// from LS
	get pageParamsPrefFromStorage() {
		return getFromStorage(window.localStorage, this.pageParamsPrefKey, undefined, 'getItem');
	}

	set pageParamsPref(_value) {
		const value = jsonStringify(_value);

		this.pirSessionStorage.set(this.pageParamsPrefKey, value);
		window.localStorage.setItem(this.pageParamsPrefKey, value);
	}

	get hoverCellCardComponentRef() {
		return this.hoverCellCard;
	}

	// it will set hoverCellCard when cell opens and destroy when it closes.
	set hoverCellCardComponentRef(hoverCellCardRef) {
		this.hoverCellCard = hoverCellCardRef;
	}
}
