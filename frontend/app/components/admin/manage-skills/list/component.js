import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { isEmpty } from '@ember/utils';
import { jsonStringify } from 'freshservice/utils/common';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { AGENT_LIST_TABLE_HEADERS, AGENT_LIST_TABLE_CONFIG, MAX_SKILLS_LIMIT, getFilterFieldsSchema } from 'freshservice/constants/admin/manage-skills';

class FilterView {
	@tracked queryHash;
	changedAttributes = () => { return this.queryHash?.length ? { queryHash: this.queryHash } : {}}
}
export default class AdminManageSkillsListComponent extends Component {
	@service intl;
	@service flashMessages;
	@service store;
	@service currentUser;
	@service currentAccount;
	@service fetch;

	@tracked agents = [];
	@tracked meta;
	@tracked currentPage = 1;
	@tracked perPage = AGENT_LIST_TABLE_CONFIG.PER_PAGE;
	@tracked showEmptyState = false;
	@tracked searchTerm = '';
	@tracked hasLoadedOnce = false;
	@tracked showAssociateSkillsModal = false;
	@tracked hasSearched = false;
	@tracked selectedView = new FilterView();
	@tracked showFilter = false;
	@tracked workSchedules = [];
	@tracked selectedRows = [];
	@tracked filterQuery = [];
	@tracked modelSchema = {};
	@tracked selectedAgentIds = [];

	maxSkillsLimit = MAX_SKILLS_LIMIT;

	constructor() {
		super(...arguments);
		// Restore preserved pagination state if available
		if (this.args.preservedPaginationState) {
			this.currentPage = this.args.preservedPaginationState.currentPage || 1;
			this.searchTerm = this.args.preservedPaginationState.searchTerm || '';
			this.filterQuery = this.args.preservedPaginationState.filterQuery || [];
		}
		this.fetchAgents.perform();
	}

	get filterFieldsSchema() {
		return getFilterFieldsSchema(this.intl, this.workSchedules);
	}

	get filteredFields() {
		return this.filterFieldsSchema.fields.map(field => ({ fieldName: field.name, fieldType: field.fieldType }));
	}

	get headers() {
		return AGENT_LIST_TABLE_HEADERS.map(header => {
			return {
				...header,
				label: header.label ? this.intl.t(header.label) : ''
			};
		});
	}

	get moduleConfig() {
		return { module: 'ticket' }
	}

	get columns() {
		const tableColumns = tableHeadersBuilder({
			headers: this.headers,
			tableConfig: AGENT_LIST_TABLE_CONFIG,
			checkboxColumn: AGENT_LIST_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: AGENT_LIST_TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN
		});
		return tableColumns;
	}

	get config() {
		return {
			onAgentSkillClick: this.onAgentSkillClick
		};
	}

	get isLoadingFirstTime() {
		return this.fetchAgents.isRunning && !this.hasLoadedOnce;
	}

	get isDataLoading() {
		return this.fetchAgents.isRunning && this.hasLoadedOnce;
	}

	get isFilterDataLoading() {
		return this.loadWorkSchedules.isRunning;
	}

	@(task(function* () {
		let params = {
			include_skill_count: true,
			page: this.currentPage,
			per_page: this.perPage,
			workspace_id: this.currentAccount.currentWorkspaceId,
			active: true
		};

		if (this.searchTerm) {
			params.search_term = this.searchTerm;
		}

		if (this.filterQuery.length) {
			/**
			 * Convert filter values into a uniform array of IDs
			 * - agent_license_type, workschedule → plain array of IDs (e.g., [1, 2, 3])
			 * - agent_group_id, department_id, location → array of objects with { id, value } (e.g., [{ id: 11, value: 'Capacity Management Team' }])
			 * This mapping extracts the `id` when the item is an object, otherwise keeps the plain value.
			 */
			const queryHash = this.filterQuery.map(filter => ({
				value: (() => {
					const valueArray = Array.isArray(filter.value) ? filter.value : [filter.value];
					return valueArray.map(item =>
						typeof item === 'object' && item !== null && 'id' in item
							? item.id
							: item
					);
				})(),
				condition: filter.condition,
				operator: filter.operator
			}));
			params.query = jsonStringify(queryHash);
		}

		try {
			let response = yield this.store.query('agent', params);

			this.agents = response.toArray();
			this.meta = { count: response.meta.total_count };
			this.showEmptyState = this.agents.length === 0;
		} catch {
			this.flashMessages.danger(
				this.intl.t('fs.errors.something_went_wrong')
			);
		} finally {
			this.hasLoadedOnce = true;
		}
	}).restartable())
	fetchAgents;

	@(task(function* () {
		yield this.fetch
			.request('work-schedules')
			.then((res) => {
				this.workSchedules = res.work_schedules
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).drop())
	loadWorkSchedules;

	@action
	onSearch() {
		this.currentPage = 1;
		this.hasSearched = true;
		this.updatePreservedState();
		this.fetchAgents.perform();
	}

	@action
	onInvalidLength(searchTerm) {
		if (isEmpty(searchTerm)) {
			this.searchTerm = '';
			this.hasSearched = false;
			this.onSearch();
		}
	}

	@action
	setPageNav({ page }) {
		this.currentPage = page;
		this.updatePreservedState();
		this.fetchAgents.perform();
	}

	@action
	onAgentSkillClick(rowData) {
		this.args.showAgentSkills?.(rowData);
	}

	@action
	applyQueries(queryHash) {
		this.filterQuery = queryHash;
		this.updatePreservedState();
		this.fetchAgents.perform();
	}


	@action
	toggleFilter() {
		this.showFilter = !this.showFilter;
		this.args.setIsFilterOpen?.(this.showFilter);
		// Load work schedules only when filter is shown and work-schedule data hasn't been fetched yet
		if (this.showFilter && this.workSchedules.length === 0) {
			this.loadWorkSchedules.perform();
		}
	}

	@action
	discardFilterChanges() {
		this.selectedView.queryHash = undefined;
		this.filterQuery = [];
		this.fetchAgents.perform();
	}
	@action
	openAssociateSkillsModal() {
		this.showAssociateSkillsModal = true;
	}

	@action
	closeAssociateSkillsModal() {
		this.showAssociateSkillsModal = false;
	}

	@action
	setSelectedRows(selectedRows) {
		this.selectedRows = selectedRows;
		this.selectedAgentIds = this.selectedRows.map(row => row.id);
	}

	@action
	onBulkAgentAssociationSuccess() {
		this.fetchAgents.perform();
		this.closeAssociateSkillsModal();
	}

	updatePreservedState() {
		if (this.args.updatePaginationState) {
			this.args.updatePaginationState({
				currentPage: this.currentPage,
				searchTerm: this.searchTerm,
				filterQuery: this.filterQuery
			});
		}
	}

}
