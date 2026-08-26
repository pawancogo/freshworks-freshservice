import Service, { inject as service } from '@ember/service';

import { storageFor } from 'ember-local-storage';
import { jsonStringify , getFromStorage } from 'freshservice/utils/common';
import window from 'ember-window-mock';
import { isEmpty } from '@ember/utils';

export default class PcrStorageService extends Service {
	@service currentUser;
	@service currentAccount;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;
	moduleConfig = null;

	@storageFor('sessions/module-view') moduleViewSessionStorage;

	setModuleConfig(moduleConfig) {
		this.moduleConfig = moduleConfig;
	}

	/**
	 * viewQueryForm preference key, to make filter open or closed
	*/

	get viewQueryFormKey() {
		return `${this.moduleConfig.viewQueryFormKey}::${this.ACC_ID}::${this.USER_ID}`;
	}

	get viewQueryFormPref() {
		return getFromStorage(window.localStorage, this.viewQueryFormKey, false, 'getItem');
	}

	set viewQueryFormPref(_value) {
		const value = jsonStringify(_value);

		window.localStorage.setItem(this.viewQueryFormKey, value);
	}

	/**
	 * viewSelected preference key, getter/setter to get recent view
	 */
	// from SS
	get viewSelected() {
		return getFromStorage(this.moduleViewSessionStorage, this.moduleConfig.selectedViewIdKey, undefined);
	}

	// from LS
	get viewSelectedFromStorage() {
		return getFromStorage(window.localStorage, this.moduleConfig.selectedViewIdKey, undefined, 'getItem');
	}

	set viewSelected(_value) {
		const value = jsonStringify({ [this.moduleConfig.viewIdKey]: _value });

		this.moduleViewSessionStorage.set(this.moduleConfig.selectedViewIdKey, value);
		window.localStorage.setItem(this.moduleConfig.selectedViewIdKey, value);
	}

	clearViewSelected() {
		this.moduleViewSessionStorage.removeItem(this.moduleConfig.selectedViewIdKey);
		window.localStorage.removeItem(this.moduleConfig.selectedViewIdKey);
	}

	/**
	 * viewQueryHash preference key, getter/setter
	 */
	// from SS
	get viewQueryHash() {
		return getFromStorage(this.moduleViewSessionStorage, this.moduleConfig.queryHashKey, null);
	}

	// from LS
	get viewQueryHashFromStorage() {
		return getFromStorage(window.localStorage, this.moduleConfig.queryHashKey, null, 'getItem');
	}

	// from LS
	get viewAdvancedQueryHashFromStorage() {
		return this.moduleConfig.advancedQueryHashKey ? getFromStorage(window.localStorage, this.moduleConfig.advancedQueryHashKey, null, 'getItem') : null;
	}

	set viewQueryHash(_value) {
		this.moduleViewSessionStorage.set(this.moduleConfig.queryHashKey, _value);
		window.localStorage.setItem(this.moduleConfig.queryHashKey, _value);
	}

	// from SS
	get viewAdvancedQueryHash() {
		return this.moduleConfig.advancedQueryHashKey ? getFromStorage(this.moduleViewSessionStorage, this.moduleConfig.advancedQueryHashKey, null) : null;
	}

	set viewAdvancedQueryHash(_value) {
		this.moduleViewSessionStorage.set(this.moduleConfig.advancedQueryHashKey, _value);
		window.localStorage.setItem(this.moduleConfig.advancedQueryHashKey, _value);
	}
	

	clearViewQueryHash() {
		this.moduleViewSessionStorage.removeItem(this.moduleConfig.queryHashKey);
		window.localStorage.removeItem(this.moduleConfig.queryHashKey);

		if(this.moduleConfig?.advancedQueryHashKey){
			this.moduleViewSessionStorage.removeItem(this.moduleConfig.advancedQueryHashKey);
			this.moduleConfig?.advancedQueryHashKey && window.localStorage.removeItem(this.moduleConfig.advancedQueryHashKey);
		}
	}


	/**
	 * Page params preference key, getter/setter
	*/
	get pageParamsPrefKey() {
		return `${this.moduleConfig.pageParamsPrefKey}::${this.ACC_ID}::${this.USER_ID}`;
	}
	
	// from SS
	get pageParamsPref() {
		return getFromStorage(this.moduleViewSessionStorage, this.pageParamsPrefKey, {});
	}

	// from LS
	get pageParamsPrefFromStorage() {
		return getFromStorage(window.localStorage, this.pageParamsPrefKey, undefined, 'getItem');
	}

	set pageParamsPref(_value) {
		const value = jsonStringify(_value);

		this.moduleViewSessionStorage.set(this.pageParamsPrefKey, value);
		window.localStorage.setItem(this.pageParamsPrefKey, value);
	}

	clearPageParams() {
		this.moduleViewSessionStorage.removeItem(this.pageParamsPrefKey);
		window.localStorage.removeItem(this.pageParamsPrefKey);
	}

	/**
	 * Table column width preference key, getter/setter
	 */
	get tableColumnWidthsPrefKey() {
		return `${this.moduleConfig?.tableColumnWidthsKey}::${this.ACC_ID}::${this.USER_ID}`;
	}

	get tableColumnWidthPref() {
		return getFromStorage(window.localStorage, this.tableColumnWidthsPrefKey, {}, 'getItem');
	}

	set tableColumnWidthPref(_value) {
		const value = jsonStringify(_value);

		window.localStorage.setItem(this.tableColumnWidthsPrefKey, value);
	}

	/**
	 * Adjacent Items list of displayIds - getter/setter.
	*/
	get adjacentItemsKey() {
		return `${this.moduleConfig.adjacentItemsKey}::${this.ACC_ID}::${this.USER_ID}`;
	}

	// from LS
	get adjacentItemsList() {
		return getFromStorage(window.localStorage, this.adjacentItemsKey, undefined, 'getItem');
	}

	set adjacentItemsList(_value) {
		// Safe handling.
		if(isEmpty(_value)) throw new Error(`Empty set operation not supported for ${this.moduleConfig.adjacentItemsKey}`);
		window.localStorage.setItem(this.adjacentItemsKey, jsonStringify(_value));
	}

	clearAdjacentItemsList() {
		window.localStorage.removeItem(this.adjacentItemsKey);
	}

	/**
	 * Table headers getter/setter
	 */
	get tableHeadersKey() {
		return `${this.moduleConfig.tableHeadersKey}::${this.ACC_ID}::${this.USER_ID}`;
	}

	get tableHeaders() {
		return getFromStorage(window.localStorage, this.tableHeadersKey , [], 'getItem');
	}

	set tableHeaders(headers) {
		window.localStorage.setItem(this.tableHeadersKey, jsonStringify(headers));
	}

	clearTableHeaders() {
		window.localStorage.removeItem(this.tableHeadersKey);
		window.localStorage.removeItem('clearModuleTableHeadersCache'); // set from legacy, will get removed after SW refactor PR.
	}
}