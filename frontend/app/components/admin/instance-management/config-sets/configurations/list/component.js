import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { underscore } from '@ember/string';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_HEADERS, TABLE_CONFIG, MODULE_CONFIG, MODULE_WISE_CONFIG_SELECTION_LIMIT } from 'freshservice/constants/admin/instance-management/configurations';

export default class InstanceManagementConfigSetsConfigurationsListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@service currentAccount;

	tableHeaders = TABLE_HEADERS;
	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG;
	module = MODULE_CONFIG.module;

	@tracked configSets = A([]);
	@tracked configSetMeta = {};
	@tracked page = 1;
	@tracked orderBy = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	@tracked orderType = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
	@tracked showConfigFilter = false;
	@tracked filterData = {};

	get rows(){
		return this.configSets.toArray();
	}

  updateRowSelectability() {
		if(this.selectedModuleConfigSelectionLimit) {
			const hasReachedLimit = this.args.selectedConfigCount >= this.selectedModuleConfigSelectionLimit;
			
			this.rows.forEach(row => {
				if(hasReachedLimit) {
					const isSelected = this.args.selectedRowIds?.includes(row.id);
					row.set('canSelect', isSelected);
				} else {
					const currentValue = row.get('canSelect');
					if(currentValue === false) {
						row.set('canSelect', true);
					}
				}
			});
		}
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

	get meta() {
		return this.configSetMeta || {};
	}

	get queryHash(){
		let data = [];
		Object.keys(this.filterData).forEach(fieldName => {
			if(fieldName === 'updatedAt' && this.filterData[fieldName] === 'created_at_time_period'){
				data.push({
					name: underscore(fieldName),
					value: this.filterData[fieldName],
					from: this.filterData['createdAtDateRange'].from,
					to: this.filterData['createdAtDateRange'].to
				});
			}
			else if(fieldName !== 'createdAtDateRange'){
				data.push({
					name: underscore(fieldName),
					value: this.filterData[fieldName]
				});
			}
		})
		return data;
	}

	get isFilterApplied(){
		return A(Object.values(this.filterData)).compact().some(value => value.length);
	}

	get isDataLoading() {
		return this.loadConfigSets.isRunning || !this.selectedModule;
	}

	get isEmptyState() {
		return !this.isDataLoading && !this.rows.length;
	}

	get selectedModule(){
		return this.args.selectedModule;
	}

	get tableInfoType(){
		return this.selectedModule?.reorderable && (this.selectedModule.banner_label || this.selectedModule.sub_group_label || this.selectedModule.group_label || this.selectedModule.module_label);
	}

	get selectedModuleConfigSelectionLimit(){
		return MODULE_WISE_CONFIG_SELECTION_LIMIT[this.selectedModule?.module_type];
	}

	constructor() {
		super(...arguments);
		this.selectedModule && this.loadConfigSets.perform();
	}

  @action
  onTableDataFetched(data) {
    this.args.onTableDataFetched?.(data);
    this.updateRowSelectability();
  }

  @action
  handleRowSelection(...args) {
    this.args.rowSelectionCallback?.(...args);
    this.updateRowSelectability();
  }

	@(task(function* (isInit) {
		const queryParams = {
			page: (isInit ? 1 : this.page),
			per_page: this.perPage,
			order_by: this.orderBy,
			order_type: this.orderType,
			config_set_id: this.args.configSet.id,
			module_type: this.selectedModule.module_type,
			query_hash: this.queryHash,
			ws_migrate_page: this.args.isMigratePage
		};
		yield this.store.query('instance-configuration', queryParams).then((data) => {
			this.configSets = data;
			if(data.meta){
				this.configSetMeta = data.meta;
				this.page = data.meta.page || 1;
			}
			this.onTableDataFetched(data);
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
	toggleFilter(){
		this.showConfigFilter = !this.showConfigFilter;
	}

	@action
	applyFilter(filterData){
		this.filterData = filterData;
		this.toggleFilter();
		this.loadConfigSets.perform();
	}
}
