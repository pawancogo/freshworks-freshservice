import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

export default class ModuleAmsListLightTableDataCellComponent extends Component {
	@service moment;
	@service dateTimeFormats;

	get formattedDate(){
		let sameYear = TimeUtil.isCurrentYear(this.args.value, this.moment);
		let formatName = sameYear ? 'dateTimeWithoutYearAt' : 'fullDateTimeAt';
		let format = this.dateTimeFormats.getFormat[formatName];
		return this.args.value ? TimeUtil.formatDate(this.args.value, format, this.moment) : '--';
	}

}
