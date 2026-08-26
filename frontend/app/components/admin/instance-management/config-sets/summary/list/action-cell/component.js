import Component from '@glimmer/component';
import { STATUS_CLASS } from 'freshservice/constants/admin/instance-management/config-set';

export default class InstanceManagementConfigSetsSummaryListActionCellComponent extends Component {
	get actionClass(){
		return STATUS_CLASS(this.args.row.actionType);
	}
}