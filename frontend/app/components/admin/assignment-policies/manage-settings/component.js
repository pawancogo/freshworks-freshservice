import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { getSettingsTableColumns, getFilterFieldsSchema, SETTINGS_MAP } from 'freshservice/constants/admin/assignment-policies';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { jsonStringify } from 'freshservice/utils/common';

class FilterView {
	@tracked queryHash;
	changedAttributes = () => { return this.queryHash?.length ? { queryHash: this.queryHash } : {}}
}

export default class ManageSettingsComponent extends Component {
	@tracked currentPage = 1
	@tracked perPage = this.args.perPage || 30;
	@tracked selectedView = new FilterView();
	@tracked showFilter = false;
	@tracked workSchedules = [];
	@tracked searchTerm = '';
	@tracked meta = {};
	@tracked filterQuery = [];
	@tracked agentsList = [];
	@tracked pageLoad = true;
	columns = getSettingsTableColumns(this.args.selectedSetting.key, this.intl);
	filterFieldsSchema = getFilterFieldsSchema(this.intl, this.currentAccount.currentWorkspaceId);
	filteredFields = this.filterFieldsSchema.fields.map(field => ({ fieldName: field.name, fieldType: field.fieldType }));

	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentAccount;

	constructor() {
		super(...arguments);
		this.loadAgents.perform();
		if(this.args.selectedSetting.key === SETTINGS_MAP.workSchedule) {
			this.loadWorkSchedules.perform();
		}
	}

	get moduleConfig() {
		return  { module: this.args.module, workSchedules: this.workSchedules };
	}

	get filterModuleConfig() {
		return { module: this.args.module }
	}

	get showEmptyState() {
		return !this.loadAgents.isRunning && !this.agentsList.length;
	}

	get initialLoad() {
		return this.pageLoad && (this.loadAgents.isRunning || this.loadWorkSchedules.isRunning);
	}

	get bulkBtntext() {
		return this.args.selectedSetting.key === SETTINGS_MAP.workSchedule ? this.intl.t('fs.assignment_policies.manage_settings.update_ws') : this.intl.t('fs.assignment_policies.manage_settings.assign_load');
	}

	get showTableLoader() {
		return this.loadAgents.isRunning || this.bulkUpdate.isRunning;
	}

	handleError(err) {
		const msg = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
		this.flashMessages.danger(msg);
	}

	@action
	onSearch({ searchTerm }) {
		this.searchTerm = searchTerm;
		this.currentPage = 1;
		this.loadAgents.perform();

	}

	@action
	setPageNav({ page }) {
		this.currentPage = page;
		this.loadAgents.perform();
	}

	@action
	applyQueries(queryHash) {
		this.filterQuery = queryHash;
		this.currentPage = 1;
		this.loadAgents.perform();
	}


	@action
	toggleFilter() {
		this.showFilter = !this.showFilter;
	}

	@action
	discardFilterChanges() {
		this.selectedView.queryHash = undefined;
		this.currentPage = 1;
		this.filterQuery = [];
		this.loadAgents.perform();
	}

	@(task(function* () {
		yield this.fetch
			.request('work-schedules')
			.then((res) => {
				this.workSchedules = res.work_schedules;
				this.pageLoad = this.loadAgents.isRunning;
			})
			.catch((err) => {
				this.handleError(err);
			});
	}).drop())
	loadWorkSchedules;

	@(task(function* () {
		let query = `page=${this.currentPage}&workspace_id=${this.currentAccount.currentWorkspaceId}`
		if(this.searchTerm.length > 1) {
			query = query + `&search_term=${encodeURIComponent(this.searchTerm)}`
		}
		if(this.filterQuery.length) {
			const queryHash = this.filterQuery.map(filter => ({
				value: filter.value.map(item => item.id),
				condition: filter.condition,
				operator: filter.operator
			}));
			query = query + `&query=${encodeURIComponent(jsonStringify(queryHash))}`
		}
		yield this.fetch
			.request(`agents?${query}`)
			.then((res) => {
				this.agentsList = res.agents.map(agent => {
					const moduleLoadLimit = agent.workload_configs?.find(config => config.module_name === this.args.module);
					return {
						...agent,
						load_limit: moduleLoadLimit?.load_limit || 0
					}
				});
				this.meta = { count: res.meta.total_count };
				this.pageLoad = this.loadWorkSchedules.isRunning;
			})
			.catch((err) => {
				this.handleError(err);
			});
	}).drop())
	loadAgents;

	@(task(function* (rows, selected) {
		const payload = { ids: rows.map(row => row.id) };
		if (this.args.selectedSetting.key === SETTINGS_MAP.workSchedule) {
			payload.work_schedule_id = selected;
		} else if (this.args.selectedSetting.key === SETTINGS_MAP.load) {
			payload.workload_configs = [{ module_name: this.args.module, load_limit: +selected }];
		}
		yield this.fetch
			.request(`agents/bulk-update`, {
			method: 'PUT',
			body: payload,
		})
			.then(() => {
				this.loadAgents.perform();
				const successMsg = this.args.selectedSetting.key === SETTINGS_MAP.workSchedule ? 'fs.assignment_policies.manage_settings.ws_bulk_update_success' : 'fs.assignment_policies.manage_settings.load_bulk_update_success';
				this.flashMessages.success(this.intl.t(successMsg, { count: rows.length }));
			})
			.catch((err) => {
				this.handleError(err);
			});
	}).drop())
	bulkUpdate;
}
