import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { tracked } from '@glimmer/tracking';
import { get,computed } from '@ember/object';

const ORDERED_STATUS_CODE = 25;

export default class DeliveryDateCell extends Component {
	@service moment
	@service dateTimeFormats

	@tracked model = this.args.row.content;
	
	@computed('args.value')
	get value() {
		return this.args.value;
	}
	
    get formattedDate() {
		let format = this.dateTimeFormats.getFormat['dateWithoutDay'];
		if (this.value) {
			return TimeUtil.formatDate(this.value, format, this.moment);
		} else {
			return "-";
		}
	}

	get isDateElapsed() {
		return TimeUtil.isPastDate(this.value) && get(this.model, 'status') == ORDERED_STATUS_CODE;
	}
}