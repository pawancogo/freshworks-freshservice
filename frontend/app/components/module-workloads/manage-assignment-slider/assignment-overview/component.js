import Component from '@glimmer/component';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';

import { task } from 'ember-concurrency';
import { action } from "@ember/object";
import { tracked } from "@glimmer/tracking";
import { DELIMITER, ALLOCATION_STATUS_TYPE } from 'freshservice/constants/workload';
import { inject as service } from '@ember/service';

const DEFULT_METRICS = {
	total: 0,
	unplanned: 0,
	overdue: 0
};

export default class ModuleWorkloadsManageAssignmentSliderAssignmentOverviewComponent extends Component {
	delimiter = DELIMITER.DOT;
	agentColorCount = SCHEDULE_CONSTANTS.AGENT_AVATAR_BG_COLORS_COUNT;
	effortTypePostfixlMapping = {
		'percent': 'fs.workload.assignment.manage.percent',
		'available_hours_percent': 'fs.workload.assignment.manage.percent'
	}

	effortTypeLabelMapping = {
		'item_assigned': 'fs.workload.headers.effort.item_assigned',
		'hour': 'fs.workload.headers.effort.hour',
		'percent': 'fs.workload.headers.effort.hour',
		'available_hours': 'fs.workload.headers.effort.available_hours',
		'available_hours_percent': 'fs.workload.headers.effort.available_hours'
	}

	@service('workload') workloadService;
	@service store;
	@service intl;
	@service fetch;

	@tracked user = null;
	@tracked agentAssignmentMetrics = null;
	@tracked unAccessibleCount = 0;

	get effortTypePostfix() {
		return this.args.cellClickData.effortType in this.effortTypePostfixlMapping ? this.intl.t(this.effortTypePostfixlMapping[this.args.cellClickData.effortType]) : '';
	}

	get effortTypeLabel() {
		return this.effortTypeLabelMapping[this.args.cellClickData.effortType];
	}

	get isLoading() {
		return this.fetchAssignmentMetrics.isRunning;
	}

	get canShowUnaccessibleCount() {
		return !(this.unAccessibleCount === 0);
	}


	get getAllocationStatus() {
		const allStatus = {
			[ALLOCATION_STATUS_TYPE.UNDER_ALLOCATION]: this.intl.t('fs.workload.cell.allocation_type.under_allocated'),
			[ALLOCATION_STATUS_TYPE.OPTIMAL_ALLOCATION]: this.intl.t('fs.workload.cell.allocation_type.optimally_allocated'),
			[ALLOCATION_STATUS_TYPE.OVER_ALLOCATION]: this.intl.t('fs.workload.cell.allocation_type.over_allocated'),
			[ALLOCATION_STATUS_TYPE.NO_ALLOCATION]: this.intl.t('fs.workload.cell.allocation_type.not_allocated')
		}
		return allStatus[this.args.cellClickData.sliderStatus.status];
	}

	async getTotalUnAccessibleAssignments() {
		let entityMetricsUrl = `workload/entity-metrics?user_ids=${this.args.userId}&period=${this.args.cellClickData.period}&entity_types=${this.args.entityFilters}`;
		this.args.planType === 'planned' ? entityMetricsUrl += '&planned=true' : this.args.planType === 'unplanned' ? entityMetricsUrl += '&planned=false' : '';
		let responseData = await this.fetch.request(entityMetricsUrl, {
			method: 'GET'
		});
		let entityResponse = Object.values(responseData);
		let entitySum = 0;
		if (entityResponse.length) {
			entitySum = entityResponse.reduce((entityInitial, entityNext) => entityInitial + entityNext);
		}
		this.unAccessibleCount = this.args.cellClickData.sliderStatus.assignments ? Math.abs(entitySum - this.args.cellClickData.sliderStatus.assignments.item_count) : 0;
	}

	// task to fetch assignment metrics
	@task(function* () {
		try {
			if (this.args.userId) {
				this.agentAssignmentMetrics = yield this.workloadService.getAssignmentsMetrics(this.args.userId);
			}
		} catch {
			this.agentAssignmentMetrics = DEFULT_METRICS;
		}
	}).restartable() fetchAssignmentMetrics;

	@action
	fetchMetricsInfo() {
		this.fetchAssignmentMetrics.perform();
		if (this.args.isCellClick) {
			this.getTotalUnAccessibleAssignments();
		}
	}

	@action
	loadEntityMetrics() {
		this.getTotalUnAccessibleAssignments();
	}
}
