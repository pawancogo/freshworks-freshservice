import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';

import { isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

export default class UiComponentsEmberTableWrapperCommonCellComponentsDateCellComponent extends Component {
	@service moment;
	@service dateTimeFormats;

	get formattedDate() {
		const formatName = this.args.column.dateOnly
			? 'dateWithoutDayFormatted'
			: 'dateTimeAtWithoutDayFormatted';
		const format = this.dateTimeFormats.getFormat[formatName];

		// YYYY-MM-DD format
		if(isPresent(this.args.value)) {
			if(this.args.value.length === 10) {
				let zoneValue = this.moment.moment(this.args.value, 'YYYY-MM-DD').startOf('day').format().split('T');
				return this.moment.moment(`${this.args.value}T${zoneValue[1]}`).locale('en').format(format);
			} else {
				return TimeUtil.formatDate(this.args.value, format, this.moment);
			}
		} else {
			return '-';
		}
	}
}
