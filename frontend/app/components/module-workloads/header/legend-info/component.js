import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { GANTT_STATUS_CATEGORY, ALLOCATION_THRESHOLD_TYPE } from 'freshservice/constants/workload';
export default class ModuleWorkloadsHeaderLegendInfoComponent extends Component {
	ganttLegends = GANTT_STATUS_CATEGORY;

	@service intl;
	@service store;
	@service currentAccount;

	@tracked settings = this.args.settings;

	get cellLegends() {
		return [
			{
				label: this.intl.t('fs.workload.cell.threshold_type.under_allocated'),
				type: ALLOCATION_THRESHOLD_TYPE.UNDER,
				threshold: `<${this.findOperator(this.settings.low_workload.inclusive)}${this.settings.low_workload.percentage}%`,
				isVisible: true
			},
			{
				label: this.intl.t('fs.workload.cell.threshold_type.optimally_allocated'),
				type: ALLOCATION_THRESHOLD_TYPE.OPTIMALLY,
				threshold: `>${this.findOperator(this.settings.low_workload.inclusive, true)}${this.settings.low_workload.percentage}%, <${this.findOperator(this.settings.high_workload.inclusive, true)}${this.settings.high_workload.percentage}%`,
				isVisible: this.optimalVisiblity
			},
			{
				label: this.intl.t('fs.workload.cell.threshold_type.over_allocated'),
				type: ALLOCATION_THRESHOLD_TYPE.OVER,
				threshold: `>${this.findOperator(this.settings.high_workload.inclusive)}${this.settings.high_workload.percentage}%`,
				isVisible: true
			},
			{
				label: this.intl.t('fs.workload.cell.threshold_type.not_allocated'),
				type: ALLOCATION_THRESHOLD_TYPE.NOT,
				threshold: '=0%',
				isVisible: true
			},
      {
				label: this.intl.t('fs.workload.cell.threshold_type.holiday'),
				type: ALLOCATION_THRESHOLD_TYPE.HOLIDAY,
				isVisible: true
			},
		];
	}

	get optimalVisiblity() {
		let allocationLevels = this.settings;
		let lowPercentage = allocationLevels.low_workload.inclusive ? allocationLevels.low_workload.percentage : allocationLevels.low_workload.percentage - 1;
		let highPercentage = allocationLevels.high_workload.inclusive ? allocationLevels.high_workload.percentage : allocationLevels.high_workload.percentage + 1;
		return (highPercentage - lowPercentage) > 1;
	}

	findOperator(operator, optimal = false) {
		return (operator && !optimal) || (!operator && optimal) ? '=' : '';
	}
}
