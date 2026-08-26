import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

// Constants
import {
	DETAILS_MODAL_PROPERTIES
} from 'freshservice/constants/relationship-map';

export default class TPCard extends Component {

	@service intl;
	@service moment;
	@service dateTimeFormats;

	get issue() {
		return this.args.issue;
	}

	get module() {
		return this.args.issueTab.module;
	}

	get isChange() {
		return this.module === 'changes';
	}

	get issueLabel() {
		return `${this.issue.subject} #${this.issue.human_display_id}`;
	}

	get type() {
		return this.isChange
			? this.issue.change_type
			: this.issue.release_type;
	}

	get bannerType() {
		let type = this.type.toLowerCase().replace('-', '_');
		return DETAILS_MODAL_PROPERTIES.BANNER_TYPE[type] || DETAILS_MODAL_PROPERTIES.BANNER_TYPE.default;
	}

	get dateFormat() {
		return this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
	}

	get issueNavigationURL() {
		let id = this.issue.human_display_id.split('-')[1];

		return `itil/${this.module}/${id}`;
	}

	get startDate() {
		let startDate = this.isChange
			? this.issue.planned_start_date
			: this.issue.work_start_date;
		
		return startDate && TimeUtil.formatDate(startDate, this.dateFormat, this.moment)
	}

	get endDate() {
		let endDate = this.isChange
			? this.issue.planned_end_date
			: this.issue.work_end_date;
		
		return endDate && TimeUtil.formatDate(endDate, this.dateFormat, this.moment)
	}
}
