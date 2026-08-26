import moment from 'moment';
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { ENTITY_TYPE, DATE_FIELD_MAPPING, DATE_BANNER_LABEL_MAPPING, DATE_FORMAT } from 'freshservice/constants/workload';

export default class ModuleWorkloadsManageAssignmentSliderDateBannerComponent extends Component {
	@service intl;
	@service moment;
	@service store;
	@service currentUser;

	get label() {
		let title = '';
		if (this.args.entityName === ENTITY_TYPE.PROJECT_TASK && this.args.fieldName === 'due_by') {
			title = this.intl.t('fs.workload.assignment.planned_end_date_timezone');
		} else {
			title = this.intl.t(DATE_BANNER_LABEL_MAPPING[this.args.fieldName]);
		}
		return title;
	}

	get hasConflict() {
		return this.timezone && this.currentUser.timeZone !== this.timezone;
	}

	get formattedDate() {
		let date = this.args.modelSchema[DATE_FIELD_MAPPING[this.args.fieldName]];
		let dateValue = this.intl.t('fs.common.not_set');
		if (date && this.timezone) {
			dateValue = moment.tz(date, timeZoneMap[this.timezone]).format(DATE_FORMAT.TIMEZONE_CONFLICT_FORMAT);
		}
		return dateValue;
	}

	// ! TODO - Move to a common class along with other reusuable methods
	get timezone() {
		let agentId = this.args.modelSchema?.get(this.args.agentKey);
		if (agentId && agentId !== -1) {
			let isTask = this.args.entityName === 'project_task';
			let record = this.store.peekRecord(isTask ? 'user' : 'agent', agentId);
			return record['timeZone'];
		}
		return '';
	}
}
