/* 
	This file will be used extensively in phase 2 implementation with sort by sort type, etc 
	For now it services only the queryForm sidebar's open/close status 
*/
import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';

export default class BoardsService extends Service {
	@service currentUser;
	@service currentAccount;

	@storageFor('boards') boardPreference;

	/**
	 * boardQueryFormKey preference key, getter/setter
	 */
	 boardQueryFormKey = `isBoardQueryFormExpanded::${this.currentAccount.id}::${this.currentUser.userId}`;

	get boardQueryFormPref() {
		return this.boardPreference.get(this.boardQueryFormKey);
	}

	set boardQueryFormPref(value) {
		this.boardPreference.set(this.boardQueryFormKey, value);
	}
}
