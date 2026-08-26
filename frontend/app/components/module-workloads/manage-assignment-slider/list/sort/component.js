import Component from '@glimmer/component';

import { A } from '@ember/array';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';
import { SORT_ORDER } from 'freshservice/constants/workload';

const SORT_BY = {
	CREATED_AT: 'created_at',
	UPDATED_AT: 'updated_at',
	PLANNED_START_DATE: 'planned_start_date',
	PLANNED_END_DATE: 'planned_end_date',
	DUE_BY: 'due_by',
	DUE_DATE: 'due_date',
	PRIORITY: 'priority',
	PRIORITY_ID: 'priority_id',
	STATUS_ID:'status_id',
	STATUS: 'status'
};

export default class ModuleWorkloadsManageAssignmentSliderListSortComponent extends Component {
	@service intl;

	get selectedSortOption() {

		return this.allSortOptions.findBy('value', this.args.sortBy);
	}

	get selectedSortOrder() {
		return this.sortOrders.findBy('value', this.args.sortOrder);
	}

	get sortOrders() {
		return A([
			{
				label: this.intl.t('fs.common.dir_asc'),
				value: SORT_ORDER.ASC
			},
			{
				label: this.intl.t('fs.common.dir_desc'),
				value: SORT_ORDER.DESC
			}
		]);
	}

	get filteredSortOptions() {
		return this.args.sortOptions.map((sortOption) => this.allSortOptions.findBy('value', sortOption));
	}

	get allSortOptions() {
		return A([
			// Used in Itil tasks sort
			{
				label: this.intl.t('fs.common.due_by_time'),
				value: SORT_BY.DUE_DATE
			},
			// Used in Tickets and Problems
			{
				label: this.args.currentEntityType.includes('project_task') ? this.intl.t('freshrelease.end_date') : this.intl.t('fs.common.due_by_time'),
				value: SORT_BY.DUE_BY
			},
			// Used in TCPR, Itil task & Project tasks
			{
				label: this.intl.t('fs.workload.sort_options.created_date'),
				value: SORT_BY.CREATED_AT
			},
			{
				label: this.intl.t('fs.workload.sort_options.last_updated_date'),
				value: SORT_BY.UPDATED_AT
			},
			{
				label: this.intl.t('fs.workload.sort_options.planned_start_date'),
				value: SORT_BY.PLANNED_START_DATE
			},
			{
				label: this.intl.t('fs.workload.sort_options.planned_end_date'),
				value: SORT_BY.PLANNED_END_DATE
			},
			{
				label: this.intl.t('fs.common.priority'),
				value: SORT_BY.PRIORITY
			},
			{
				label: this.intl.t('fs.common.status'),
				value: SORT_BY.STATUS
			},
			{
				label: this.intl.t('fs.common.priority'),
				value: SORT_BY.PRIORITY_ID
			},
			{
				label: this.intl.t('fs.common.status'),
				value: SORT_BY.STATUS_ID
			}
		]);
	}

	@action
	doSort(sortOption, sortOrder, dropdown) {
		this.args.doSort((sortOption || this.selectedSortOption).value, (sortOrder || this.selectedSortOrder).value);
		dropdown.actions.close();
	}
}
