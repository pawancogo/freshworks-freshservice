import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_HEADERS, TABLE_CONFIG, MODULE_CONFIG } from 'freshservice/constants/admin/instance-management/dependencies';

export default class InstanceManagementConfigSetsDependenciesListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;

	tableHeaders = TABLE_HEADERS;
	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG;
	module = MODULE_CONFIG.module;

	@tracked orderBy = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	@tracked orderType = TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
	@tracked page = this.args.dependencyMeta?.page || 1;
	@tracked dependencies = this.args.dependencyItems;

	get rows(){
		return this.dependencies;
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

	get configSetURL(){
		const wsPrefix = workspaceUrlPrefix(true);
		return `${wsPrefix}/instance-management/config-sets/${this.args.configSetId}`;
	}

	@(task(function* () {
		yield this.fetch.request(`${this.configSetURL}/missing-dependency-response?page=${this.page}&per_page=${this.perPage}&dep_order_by=${this.orderBy}&dep_order_type=${this.orderType}`).then((data) =>{
			this.dependencies = data.config_set_items;
			if(data.meta){
				this.dependencyMeta = data.meta;
				this.page = data.meta.page || 1;
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) loadDependencies;

	@action
	onSort({page, dir, sortBy}){
		this.page = page;
		this.orderBy = sortBy;
		this.orderType = dir;
		this.loadDependencies.perform();
	}

	@action
	onPageChange({page}) {
		this.page = page;
		this.loadDependencies.perform();
	}

	constructor() {
		super(...arguments);
		this.moduleConfig['configTypes'] = this.args.configTypes;
	}
}
