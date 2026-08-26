import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { ON_CALL_RESPONDER_STATUS } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class AppComponentsOncallResponderStatusComponent extends Component {

	@service intl;

	oncallResponderStatus = ON_CALL_RESPONDER_STATUS;

	get status() {
		const statusKeyMap = {
			1: 'fs.tickets.oncall_details.notification_trigger_info',
			13: 'fs.tickets.oncall_details.notification_disabled',
			15: 'fs.tickets.oncall_details.escalation_stopped',
			17: 'fs.tickets.oncall_details.no_ongoing_shift_banner',
			18: 'fs.tickets.oncall_details.ep_not_matched'
		};

		let noteKey;
		const statusKey = Object.keys(statusKeyMap).find(key => key == this.args.model.status.id);
		noteKey = statusKey && statusKeyMap[statusKey];
		if(this.args.model.assignedTo && statusKey == this.oncallResponderStatus.NOTIFICATION_NOT_TRIGGERED) {
			noteKey = 'fs.tickets.oncall_details.agent_was_assigned';
		}
		return noteKey ? this.intl.t(noteKey) : '';
	}
}