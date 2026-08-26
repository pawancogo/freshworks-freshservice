import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_HEADERS, TABLE_CONFIG, MODULE_CONFIG } from 'freshservice/constants/admin/instance-management/config-set';

export default class InstanceManagementConfigSetsListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service flashMessages;

	tableHeaders = TABLE_HEADERS(this.isMigratePage);
	perPage = TABLE_CONFIG.PER_PAGE;
	module = MODULE_CONFIG.module;

	@tracked moduleConfig = MODULE_CONFIG;
	@tracked configSets = [];
	@tracked configSetMeta = {};
	@tracked page = 1;
	@tracked orderBy = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	@tracked orderType = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
	@tracked showConfigSetModal = false;
	@tracked reloadTable = false;

	get rows(){
		return this.configSets.toArray();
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
		return TABLE_CONFIG.SORT_PARAMS(this.intl, this.isMigratePage);
	}

	get meta() {
		return this.configSetMeta || {};
	}

	get isDataLoading() {
		return this.loadConfigSets.isRunning;
	}

	get isEmptyState() {
		return !this.isDataLoading && !this.rows.length;
	}

	get isMigratePage(){
		return this.args.isMigratePage;
	}

	constructor() {
		super(...arguments);
		set(this.moduleConfig, 'isMigratePage', this.isMigratePage);
		this.loadConfigSets.perform();
	}

	@(task(function* (isInit) {
		const queryParams = {
			page: (isInit ? 1 : this.page),
			per_page: this.perPage,
			order_by: this.orderBy,
			order_type: this.orderType,
			operation_type: 'export_set',
			operation_context: 'selective_sync'
		};
		if(this.isMigratePage){
			queryParams['operation_context'] = 'workspace_migration';
		}
		yield this.store.query('config-set', queryParams).then((data) => {
			this.configSets = data;
			if(data.meta){
				this.configSetMeta = data.meta;
				this.page = data.meta.page || 1;
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) loadConfigSets;

	@action
	onPageChange({page}) {
		this.page = page;
		this.loadConfigSets.perform();
	}

	@action
	onSort({page, dir, sortBy}){
		this.page = page;
		this.orderBy = sortBy;
		this.orderType = dir;
		this.loadConfigSets.perform();
	}

	@action
	openConfigSetModal(){
		if(this.args.clonedInstances.length || this.isMigratePage){
			this.showConfigSetModal = true;
		}
	}

	@action
	closeConfigSetModal(reloadTable){
		this.showConfigSetModal = false;
		if(reloadTable){
			this.reloadTable = true;
		}
	}
}
