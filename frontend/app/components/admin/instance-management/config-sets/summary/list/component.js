import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_HEADERS, SYNC_TABLE_HEADERS, TABLE_CONFIG, MODULE_CONFIG } from 'freshservice/constants/admin/instance-management/config-set-items';

export default class InstanceManagementConfigSetsSummaryListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;

	tableHeaders = TABLE_HEADERS;
	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG;
	module = MODULE_CONFIG.module;

	@tracked configSets = A([]);
	@tracked configSetMeta = {};
	@tracked page = 1;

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

	get meta() {
		return this.configSetMeta || {};
	}

	get isDataLoading() {
		return this.loadConfigSets.isRunning;
	}

	get isEmptyState() {
		return !this.isDataLoading && !this.rows.length;
	}

	constructor() {
		super(...arguments);
		this.moduleConfig['configTypes'] = this.args.configTypes;
		if(this.args.configSet.status !== 'not_initiated'){
			this.tableHeaders = SYNC_TABLE_HEADERS;
		}
		this.loadConfigSets.perform();
	}

	@(task(function* (isInit) {
		const queryParams = {
			page: (isInit ? 1 : this.page),
			per_page: this.perPage,
			id: this.args.configSet.id,
			module_type: this.args.selectedModule.module_type
		};
		yield this.store.query('config-set-item', queryParams).then((data) => {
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
}
