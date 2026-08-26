import { tracked } from '@glimmer/tracking';
import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';

import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';
import { getModuleDataFromLS, setModuleDataInLS, removeModuleDataInLS } from 'freshservice/utils/local-storage';
import { jsonStringify, getFromStorage } from 'freshservice/utils/common'
import { API_TASK_TYPE_MAPPING } from 'freshservice/constants/common/tasks';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { MarketplaceDataConst } from 'freshservice/constants/marketplace-data-util';

export default class TasksService extends Service {
	@service currentUser;
	@service currentAccount;
	@service store;
	@service marketplaceAdapter;
	@service moment;
	@service marketplaceDataApi;

	@tracked isViewLoading = false;

	@storageFor('sessions/module-view') moduleViewSessionStorage;  // common component storages
	@storageFor('sessions/tasks') tasksSessionStorage; // task module storages

	ACC_ID = this.currentAccount.id;
	USER_ID = this.currentUser.userId;
	taskListTableHeaders = `tasksListTableHeaders::${this.ACC_ID}::${this.USER_ID}`;
	tableColumnWidthsPrefKey = `tasksListTableColumnWidths::${this.ACC_ID}::${this.USER_ID}`;
	pageParamsPrefKey = `tasksListPageParams::${this.ACC_ID}::${this.USER_ID}`;
	viewQueryFormKey = `tasksListViewQueryFormExpanded::${this.ACC_ID}::${this.USER_ID}`;
	taskModalUpdateFn = null;

	/**
	 * Table headers getter/setter
	 */
	get tableHeaders() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, this.taskListTableHeaders, []);
	}

	set tableHeaders(headers) {
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.taskListTableHeaders, headers);
	}

	clearTableHeaders() {
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.taskListTableHeaders, []);
	}

	/**
	 * Table column width preference key, getter/setter
	 */
	get tableColumnWidthPref() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, this.tableColumnWidthsPrefKey, {});
	}

	set tableColumnWidthPref(value) {
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.tableColumnWidthsPrefKey, value);
	}

	/**
	* Page params preference key, getter/setter
	*/

	clearPageParams() {
		this.tasksSessionStorage.removeItem(this.pageParamsPrefKey);
		removeModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.pageParamsPrefKey);
	}

	// from LS
	get pageParamsPrefFromStorage() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, this.pageParamsPrefKey, null);
	}

	// from SS
	get pageParamsPref() {
		return getFromStorage(this.tasksSessionStorage, this.pageParamsPrefKey, null)
	}

	set pageParamsPref(_value) {
		const value = jsonStringify(_value);
		this.tasksSessionStorage.set(this.pageParamsPrefKey, value);
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.pageParamsPrefKey, value);
	}

	// from LS
	get viewQueryHashFromStorage() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.queryHashKey, null);
	}

	// from SS
	clearViewQueryHash() {
		this.moduleViewSessionStorage.removeItem(MODULE_CONFIG.queryHashKey);
		removeModuleDataInLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.queryHashKey);
	}

	get viewQueryHash() {
		return getFromStorage(this.moduleViewSessionStorage, MODULE_CONFIG.queryHashKey, null);
	}

	set viewQueryHash(_value) {
		this.moduleViewSessionStorage.set(MODULE_CONFIG.queryHashKey, _value);
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.queryHashKey, _value);
	}

	/**
	 * selectedView preference key, getter/setter
	 */
	clearSelectedView() {
		this.tasksSessionStorage.removeItem(MODULE_CONFIG.selectedViewIdKey);
		removeModuleDataInLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.selectedViewIdKey);
	}

	// from LS
	get selectedViewFromStorage() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.selectedViewIdKey, null);
	}

	// from SS
	get selectedView() {
		return getFromStorage(this.tasksSessionStorage, MODULE_CONFIG.selectedViewIdKey, null);
	}

	set selectedView(_value) {
		const value = jsonStringify({ [MODULE_CONFIG.viewIdKey]: _value });
		this.tasksSessionStorage.set(MODULE_CONFIG.selectedViewIdKey, value);
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, MODULE_CONFIG.selectedViewIdKey, value);
	}

	/**
	 * viewQueryForm preference key, getter/setter
	 */

	get viewQueryFormPref() {
		return getModuleDataFromLS(MODULE_CONFIG.tasksCacheKey, this.viewQueryFormKey, null);
	}

	set viewQueryFormPref(_value) {
		setModuleDataInLS(MODULE_CONFIG.tasksCacheKey, this.viewQueryFormKey, _value);
	}

	async loadTaskFormFields(taskableTypeParams, module) {
		let taskableType = module ? taskableTypeParams : API_TASK_TYPE_MAPPING[taskableTypeParams];
		let fields = this.store.peekAll(`${taskableType}-task-field`);
		if(!fields.length) {
			fields = await this.store.query(`${taskableType}-task-field`, { include_deleted_choices : true })
		}
		return fields;
	}

	get updateTaskModal() {
		return this.taskModalUpdateFn;
	}

	set updateTaskModal(fn) {
		this.taskModalUpdateFn = fn;
	}

	__prepareEventData(tasks) {
		if (tasks) {
			let attribute = 'task';
			let keyMap = MarketplaceDataConst.keyMapping[attribute];
			tasks = Array.isArray(tasks) ? tasks: [tasks];

			let data = this.marketplaceDataApi.formatData(tasks, keyMap);

			if (data) data.forEach(data => data.id = parseInt(data.id));

			return data;
		}
	}

	publishTaskAddOrUpdateEventToMKP(page, tasks, isNew) {
		let isMKPInitialized = this.marketplaceAdapter.isMarketplaceScriptInitialized;
		if (isMKPInitialized && page) {
			const type = MarketplaceConstants.eventMap[page];

			if (type) {
				const eventName = isNew ? 'taskAdded' : 'taskUpdated';
				let eventData = this.__prepareEventData(tasks);
				eventData = eventData?.[0];
				this.marketplaceAdapter.publishEvent({ type: type[eventName], data: eventData});
			}
		}
	}
}
