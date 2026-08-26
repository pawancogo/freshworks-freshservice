import Component from '@glimmer/component';
import {inject as service} from '@ember/service';


export default class PRCardComponent extends Component {
		@service moment;
		@service dateTimeFormats;

		get createdDate() {
			const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
			return this.args.object.entity_created_time ? this.moment.moment(this.args.object.entity_created_time).format(dateFormat) : '';
	}
}
