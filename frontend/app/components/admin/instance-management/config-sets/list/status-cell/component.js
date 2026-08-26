import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { STATUS_CLASS } from 'freshservice/constants/admin/instance-management/config-set';

export default class InstanceManagementConfigSetsListStatusCellComponent extends Component {
	@reads('args.row') row;

	get statusClass(){
		return STATUS_CLASS(this.args.row.status);
	}

	get showJourneyStatusTooltip(){
		return this.row.moduleType === 'JourneyConfiguration' && ['partially_failed', 'partially_completed'].includes(this.row.status);
	}
}
