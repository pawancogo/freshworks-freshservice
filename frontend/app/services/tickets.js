import Service, { inject as service } from '@ember/service';

import DynamicNonFormSchemaFields from 'freshservice/Class/dynamic-non-form-schema-fields';

import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import window from 'ember-window-mock';
import { tracked } from '@glimmer/tracking';
import { storageFor } from 'ember-local-storage';
import { jsonStringify , getFromStorage } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { SR_TYPES } from 'freshservice/constants/ticket';
import { action } from '@ember/object';

// Currently holds all localStorage related manipulations
export default class TicketsService extends Service {
	@service currentUser;
	@service currentAccount;
	@service store;

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;

	// ticket module storages
	@storageFor('sessions/tickets') ticketsSessionStorage;

	/**
	 * NOTE: Replacing ember-local-storage add-on LS `set()` method usage with the native LS `setItem()` method in this file,
	 * since there seems to be a new bug in the add-on which causes the infinite-write-loop
	 * when multiple tabs opened simultaneously and all those instances tries to do write operation at the same time and ends up in an infinite loop.
	 * and thus shooting up CPU usage in each tab, causing overall tab sluggishness.
	 *
	 * As a new thumb rule,
	 *  - avoid using add-on LS `set()` for any key that is involved in the page render sequence. (route model/beforeModel hook)
	 *
	 * (the following  2lines will be removed later)
	*/
	@storageFor('tickets/list/interface') ticketsCommonStorage;
	@storageFor('module-view/interface') moduleViewCommonStorage;

	// common component storages
	@storageFor('sessions/module-view') moduleViewSessionStorage;

	@storageFor('tickets/canned-response') cannedResponseCache;

	// Added to track Opened dropdown to close when hover card opens
	listDropdown = null;

	// To close other subject hover card while SPACE is pressed
	subjectCellCard = null;

	@tracked isViewLoading = false;

	// height of title container in ticket details (subject + Cc emails + bcc emails + banned + multinav tab btns)
	@tracked headerHeight;

	// if some ticket is deleted/marked spam, below fn will updated with undoActionFn,
	// to undo previously action, call below function
	restoreRecentTicket;
	// for (child ticket, tasks, conversation) delete in ticket detail, restore action method reference will be saved here.
	restoreRecentAction;
	/**
	 * viewQueryHash preference key, getter/setter
	 */
	clearViewQueryHash() {
		this.moduleViewSessionStorage.removeItem(MODULE_CONFIG.queryHashKey);
		this.moduleViewSessionStorage.removeItem(MODULE_CONFIG.advancedQueryHashKey);
		window.localStorage.removeItem(MODULE_CONFIG.queryHashKey);
		window.localStorage.removeItem(MODULE_CONFIG.advancedQueryHashKey);
	}

	// from LS
	get viewQueryHashFromStorage() {
		return getFromStorage(window.localStorage, MODULE_CONFIG.queryHashKey, null, 'getItem');
	}

	// from LS
	get viewAdvancedQueryHashFromStorage() {
		return getFromStorage(window.localStorage, MODULE_CONFIG.advancedQueryHashKey, null, 'getItem');
	}

	// from SS
	get viewQueryHash() {
		return getFromStorage(this.moduleViewSessionStorage, MODULE_CONFIG.queryHashKey, null);
	}

	set viewQueryHash(_value) {
		this.moduleViewSessionStorage.set(MODULE_CONFIG.queryHashKey, _value);
		window.localStorage.setItem(MODULE_CONFIG.queryHashKey, _value);
	}

	// from SS
	get viewAdvancedQueryHash() {
		return getFromStorage(this.moduleViewSessionStorage, MODULE_CONFIG.advancedQueryHashKey, null);
	}

	set viewAdvancedQueryHash(_value) {
		this.moduleViewSessionStorage.set(MODULE_CONFIG.advancedQueryHashKey, _value);
		window.localStorage.setItem(MODULE_CONFIG.advancedQueryHashKey, _value);
	}

	/**
	 * viewSelected preference key, getter/setter
	 */
	clearViewSelected() {
		this.ticketsSessionStorage.removeItem(MODULE_CONFIG.selectedViewIdKey);
		window.localStorage.removeItem(MODULE_CONFIG.selectedViewIdKey);
	}

	// from LS
	get viewSelectedFromStorage() {
		return getFromStorage(window.localStorage, MODULE_CONFIG.selectedViewIdKey, undefined, 'getItem');
	}

	// from SS
	get viewSelected() {
		return getFromStorage(this.ticketsSessionStorage, MODULE_CONFIG.selectedViewIdKey, undefined);
	}

	set viewSelected(_value) {
		const value = jsonStringify({ [MODULE_CONFIG.viewIdKey]: _value });

		this.ticketsSessionStorage.set(MODULE_CONFIG.selectedViewIdKey, value);
		window.localStorage.setItem(MODULE_CONFIG.selectedViewIdKey, value);
	}

	/**
	 * Page params preference key, getter/setter
	 */
	pageParamsPrefKey = `ticketsListPageParams::${this.ACC_ID}::${this.USER_ID}`;

	clearPageParams() {
		this.ticketsSessionStorage.removeItem(this.pageParamsPrefKey);
		window.localStorage.removeItem(this.pageParamsPrefKey);
	}

	// from LS
	get pageParamsPrefFromStorage() {
		return getFromStorage(window.localStorage, this.pageParamsPrefKey, undefined, 'getItem');
	}

	// from SS
	get pageParamsPref() {
		return getFromStorage(this.ticketsSessionStorage, this.pageParamsPrefKey, {});
	}

	set pageParamsPref(_value) {
		const value = jsonStringify(_value);

		this.ticketsSessionStorage.set(this.pageParamsPrefKey, value);
		window.localStorage.setItem(this.pageParamsPrefKey, value);
	}

	/**
	 * viewQueryForm preference key, getter/setter
	 */
	viewQueryFormKey = `ticketsListViewQueryFormExpanded::${this.ACC_ID}::${this.USER_ID}`;

	get viewQueryFormPref() {
		return getFromStorage(window.localStorage, this.viewQueryFormKey, false, 'getItem');
	}

	set viewQueryFormPref(_value) {
		const value = jsonStringify(_value);

		window.localStorage.setItem(this.viewQueryFormKey, value);
	}

	/**
	 * Table column headers preference key, getter/setter
	 */
	tableColumnWidthsPrefKey = `ticketsListTableColumnWidths::${this.ACC_ID}::${this.USER_ID}`;

	get tableColumnWidthPref() {
		return getFromStorage(window.localStorage, this.tableColumnWidthsPrefKey, {}, 'getItem');
	}

	set tableColumnWidthPref(_value) {
		const value = jsonStringify(_value);

		window.localStorage.setItem(this.tableColumnWidthsPrefKey, value);
	}

	/**
	 * Table headers getter/setter
	 */
	ticketsListTableHeaders = `ticketsListTableHeaders::${this.ACC_ID}::${this.USER_ID}`;

	get tableHeaders() {
		return getFromStorage(window.localStorage, this.ticketsListTableHeaders , [], 'getItem');
	}

	set tableHeaders(headers) {
		window.localStorage.setItem(this.ticketsListTableHeaders, jsonStringify(headers));
	}

	clearTableHeaders() {
		window.localStorage.removeItem(this.ticketsListTableHeaders);
		window.localStorage.removeItem('clearModuleTableHeadersCache'); // set from legacy, will get removed after SW refactor PR.
	}

	/**
	* Recent canned responses key, getter/setter
	*/
	localCannedResponseKey = "ids";

	get cannedResponseIds() {
		return this.cannedResponseCache.get(this.localCannedResponseKey);
	}

	set cannedResponseIds(value) {
		this.cannedResponseCache.set(this.localCannedResponseKey, value);
	}

	// it will set listDropdown when dropdown opens and destroy when dropdown closes.
	set listDropdownValue(dropdown) {
		this.listDropdown = dropdown;
	}

	get subjectCellCardComponentRef() {
		return this.subjectCellCard;
	}

	// it will set subjectCellCard when subject cell opens and destroy when it closes.
	set subjectCellCardComponentRef(subjectCellRef) {
		this.subjectCellCard = subjectCellRef;
	}

	// placeholder callback used in "module-tickets/list" component for reload necessary flow
	updateHeaders() {}
	
	@(task(function* (displayId, workspaceId = null) {
		let query = { 'incident_display_id': displayId }
		
		// There is a possibility of workspaceId to be 'false' in case of single ws mode, so adding another extra check
		if(workspaceId) {
			query['wsId'] = workspaceId
		}

		return yield this.store.queryRecord('incident-notification', query, { reload: true }).then((res) =>{
			return res;
		}).catch(() => {
			return {};
		});
  }).drop()) getResponders;

	// save callback reference restore function for child ticket, tasks, conversation delete in ticket detail
	updateRestoreCallback(restoreCallback) {
		this.restoreRecentAction = () => {
			const id = restoreCallback();
			this.restoreRecentAction = null;
			return id;
		}
	}

	isServiceRequest(type) {
		return SR_TYPES.includes(type);
	}

	/**
	 *
	 * @description find oldest SR ticket in selectedEntities, if SR entity is newly created,
	 *  still return SR ticket instead of older incident ticket
	 * @returns {entity} oldest SR ticket entity
	 */
	@action
	findOldestSREntity(entities=[]) {
		let oldestSREntity = null;
		let earliestCreatedDate = null;
		let prevType = null;

		entities.forEach(val => {
			if(prevType === null || !this.isServiceRequest(prevType) || this.isServiceRequest(val.type)){
				const isCurrTicketOlder = earliestCreatedDate > val.createdAt; // smallest is oldest date
				const isPrevNonSRAndCurrSRTicket = !this.isServiceRequest(prevType) && this.isServiceRequest(val.type);

				if(earliestCreatedDate === null || isPrevNonSRAndCurrSRTicket || isCurrTicketOlder){
					prevType = val.type;
					earliestCreatedDate = val.createdAt;
					oldestSREntity = val;
				}
			}
		});

		return oldestSREntity;
	}
	/* -------------------------------------------------------------------------- */
	/**
	 * @name getDynamicNFSFieldValue
	 * @description
	 * - Used for BR condition to check value presence.
	 * - Get value method to be passed in during the instantiation of DynamicNonFormSchemaFields class
	 * @param {object} model
	 * @param {string} nfsFieldName
	 * @returns value of the field
	 */
	getDynamicNFSFieldValue(/*model, nfsFieldName*/) {
		//Utilize this code when nfs fields are need to be supported in BR condition as well.
		// if (nfsFieldName == 'resolution_notes_data') {
		// 	return model?.[nfsFieldName] || '';
		// }
		// else {} 
	}

	/**
	 * - Generic setup for fields that are not part of the form schema, but needs participation in BR
	 * - Expects getValue method to be passed as constructor param, as it is module specific.
	 */
	dynamicNFSFields = new DynamicNonFormSchemaFields({
		getDynamicNFSFieldValue: this.getDynamicNFSFieldValue.bind(this)
	});
}
