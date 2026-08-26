import Component from '@glimmer/component';

export default class AppComponentsTcprCommonSummaryPlannedDatesComponent extends Component {
    get plannedDatesConfigArray() {
		return [
			{ label: this.args.summaryFieldLabels.planned_start_date, value: this.args.model.currentPlannedStartDate, id: 'plan-start', canRender: this.args.model.currentPlannedStartDate },
			{ label: this.args.summaryFieldLabels.planned_end_date, value: this.args.model.currentPlannedEndDate, id: 'plan-end', canRender: ( this.args.model.currentPlannedStartDate && this.args.model.currentPlannedEndDate) }
		]
	}
}
