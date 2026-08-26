import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import TimeUtil from 'freshservice/utils/time-util';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { ON_CALL_RESPONDER_STATUS_LABEL_MAPPING, ON_CALL_RESPONDER_STATUS } from 'freshservice/constants/admin/itom/oncall-schedules';

export default class ModuleTicketsDetailsResponderComponent extends Component {

	@service dateTimeFormats;
	@service moment;
	@service agentsGroups;
	@service intl;
	@service store;
	@service currentAccount;

	@tracked responderGroupStatus;

	responderModel = this.args.responderModel;
	oncallResponderStatus = ON_CALL_RESPONDER_STATUS;
	scheduleRoute = EMBER_ROUTES.oncall_schedule;

	get isAgentResponder() {
		return !!this.responderModel.user;
	}
	
	get responderName() {
		let name = '';
		if(this.isAgentResponder) {
			name = this.responderModel.user.name;
		} else {
			name = this.responderModel.group_id ? this.store.peekRecord('group', this.responderModel.group_id).name : '';
		}
		return name;
	}

	get acknowledgedAt() {
		return this.timeFormat(this.responderModel.acknowledgedAt);
	}

	get acknowledgedBy() {
		const agent = this.responderModel.acknowledgedBy ? this.store.peekRecord('agent', this.responderModel.acknowledgedBy) : '';
		return agent?.name;
	}

	get scheduleId() {
		const group = this.responderModel.group_id ? this.store.peekRecord('group', this.responderModel.group_id) : '';
		return group?.ocsScheduleId;
	}

	constructor() {
		super(...arguments);
		this.responderGroupStatus = ON_CALL_RESPONDER_STATUS_LABEL_MAPPING(this.intl)[this.responderModel.status.id];
	}

	timeFormat(value) {
		const format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
		return value ? TimeUtil.formatDate(value, format, this.moment) : '';
	}
}
