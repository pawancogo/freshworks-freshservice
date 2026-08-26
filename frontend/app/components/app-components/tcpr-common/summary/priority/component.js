import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { TCPR_PRIORITY_MAPPING } from 'freshservice/constants/property';

export default class AppComponentsTcprCommonSummaryPriorityComponent extends Component {
	@service moduleFields;

	get priorityHash() {
		return isPresent(this.args.priorityHash) ? this.args.priorityHash : {
			name: this.args.model?.currentPriorityName,
			label: this.moduleFields?.[`${this.args.module}FormFields`]?.findBy('name', 'priority')?.label,
			className: TCPR_PRIORITY_MAPPING[this.args.model?.currentPriority]?.class
		}
	}
}
