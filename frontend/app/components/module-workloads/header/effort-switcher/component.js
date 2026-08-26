import Component from '@glimmer/component';
import { A } from '@ember/array';
import { action } from "@ember/object";
import { inject as service } from '@ember/service';

export default class ModuleWorkloadsHeaderEffortSwitcherComponent extends Component {
	@service intl;
	@service currentAccount;

	get selectedEffortView() {
		return this.effortViews.findBy('value', this.args.effortView);
	}

	get effortViews() {
		return A([{
			label: this.intl.t('fs.workload.headers.effort.item_assigned'),
			value: 'item_assigned'
		},
		{
			label: this.intl.t('fs.workload.headers.effort.hour'),
			value: 'hour'
		},
		{
			label: this.intl.t('fs.workload.headers.effort.percent'),
			value: 'percent'
		},
		{
			label: this.intl.t('fs.workload.headers.effort.available_hours'),
			value: 'available_hours'
		},
		{
			label: this.intl.t('fs.workload.headers.effort.available_hours_percent'),
			value: 'available_hours_percent'
		}
		]);
	}

	@action
	selectView(view, dropdown) {
		this.args.setEffortView(view);
		dropdown.actions.close();
	}
}
