import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_HEADERS, TABLE_CONFIG, MODULE_CONFIG } from 'freshservice/constants/admin/instance-management/sync-history';

export default class InstanceManagementSyncHistoryListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;

	tableHeaders = TABLE_HEADERS;
	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG;
	module = MODULE_CONFIG.module;

	@tracked syncHistory = [];
	@tracked meta = {};
	@tracked page = 1;
	@tracked orderBy = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	@tracked orderType = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;

	get rows(){
		return this.syncHistory.toArray();
	}

	get columns() {
		let tableConfig = {
			...TABLE_CONFIG,
			PRESERVE_VALUE_PATH: true
		};
		return tableHeadersBuilder({
			headers: this.headers,
			tableConfig: tableConfig,
			checkboxColumn: tableConfig.DEFAULT_CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: tableConfig.FIXED_COLS_DRAG_HANDLE_COLUMN
		});
	}

	get headers() {
		const headers = this.tableHeaders.map(header => {
			return {
				...header,
				label: this.intl.t(header.label)
			};
		});
		const columns = headers.reduce((prev, curr) => {
			if (curr.selected) prev[curr.name] = curr.position;
			return prev;
		}, {});
		const headersModel = updateHeaderModel(this.store, this.module, headers, {...columns}, []);
		return headersModel;
	}

	get sortParams(){
		return TABLE_CONFIG.SORT_PARAMS(this.intl);
	}

	get isDataLoading() {
		return this.loadSyncHistory.isRunning;
	}
	
	get isEmptyState() {
		return !this.isDataLoading && !this.rows.length;
	}

	constructor() {
		super(...arguments);
		this.loadSyncHistory.perform();
	}

	@(task(function* (isInit) {
		const queryParams = {
			page: (isInit ? 1 : this.page),
			per_page: this.perPage,
			order_by: this.orderBy,
			order_type: this.orderType,
			operation_type: 'import_set',
			operation_context: 'selective_sync'
		};
		yield this.store.query('sync-history', queryParams).then((data) => {
			this.syncHistory = data;
			if(data.meta){
				this.meta = data.meta || {};
				this.page = data.meta.page || 1;
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) loadSyncHistory;

	@action
	onPageChange({page}) {
		this.page = page;
		this.loadSyncHistory.perform();
	}

	@action
	onSort({page, dir, sortBy}){
		this.page = page;
		this.orderBy = sortBy;
		this.orderType = dir;
		this.loadSyncHistory.perform();
	}
}
