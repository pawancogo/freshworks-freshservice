import Model, { attr, belongsTo } from '@ember-data/model';
import {inject as service} from '@ember/service';

export default class WorkItem extends Model {
	@service moment;
	@service dateTimeFormats;

	@attr('string') title;
	@attr('date') entityCreatedTime;
	@attr('string') status;
	@attr('string') reporter;
	@attr('string') assignee;
	@attr('string') entityWebUrl;
	@attr('string') type;
	@attr('string') entityId;
	@attr('string') source;
	@belongsTo('change') change;

	get createdDate() {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(this.entityCreatedTime).format(dateFormat);
	}
}
