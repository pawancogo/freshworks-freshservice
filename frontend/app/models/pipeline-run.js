import Model, { attr, belongsTo } from '@ember-data/model';
import {inject as service} from '@ember/service';

export default class PipelineRun extends Model {
	@service moment;
	@service dateTimeFormats;

	@attr('string') title;
	@attr('date') entityCreatedTime;
	@attr('string') status;
	@attr('string') entityWebUrl;
	@attr('string') entityId;
	@attr('string') source;
	@attr('string') parentName;
	@attr('string') parentWebUrl;
	@belongsTo('change') change;

	get createdDate() {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(this.entityCreatedTime).format(dateFormat);
	}
}
