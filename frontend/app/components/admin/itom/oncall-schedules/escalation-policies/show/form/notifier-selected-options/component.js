import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import { EP_NOTIFIER_TYPES } from 'freshservice/constants/admin/itom/escalation-policy-form';

export default class AdminItomOCSEscalationPoliciesShowNotifierSelectedOptionComponent extends Component {

	@service('oncall-schedule') oncallScheduleService;

	get isShiftRoaster() {
		return this.args.option.notifier_type === EP_NOTIFIER_TYPES.SHIFT_ROSTER;
	}

	get isInvalidPh() {
		return (
			!this.isShiftRoaster &&
			(this.args.option?.user ? !this.oncallScheduleService.isValidUserContact(this.args.option.user) : false)
		);
	}
}
