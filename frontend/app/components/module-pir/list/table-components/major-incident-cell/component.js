import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

export default class ModulePostIncidentReportsListMajorIncidentCell extends Component {
	@service moment;
	@service store;
	@service dateTimeFormats;

	@tracked ticketModel;

	get relativeDateFromCreated() {
		return TimeUtil.getRelativeDateFromNow(
			this.ticketModel?.createdAt,
			this.moment
		);
	}

	get createdTime() {
		let sameYear = TimeUtil.isCurrentYear(
			this.ticketModel?.createdAt,
			this.moment
		);
		let formatName = sameYear ? 'dateTimeWithoutYearAt' : 'fullDateTimeAt';
		let format = this.dateTimeFormats.getFormat[formatName];

		return TimeUtil.formatDate(
			this.ticketModel?.createdAt,
			format,
			this.moment
		);
	}

	@(task(function* () {
		this.ticketModel = yield this.store.findRecord(
			'ticket',
			this.args.row.ticketId,
			{ include: 'requester' }
		);
	}).restartable())
	fetchCardContent;
}
