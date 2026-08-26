import Model, { attr, belongsTo } from '@ember-data/model';
import {inject as service} from '@ember/service';

export default class PullRequest extends Model {
	@service moment;
	@service dateTimeFormats;

	@attr('string') title;
	@attr('date') entityCreatedTime;
	@attr('string') reporter;
	@attr('string') repo;
	@attr('string') repoHtmlUrl;
	@attr('string') entityWebUrl;
	@attr('string') entityId;
	@attr('string') source;
	@attr('string') status;
	@belongsTo('change') change;

	get createdDate() {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(this.entityCreatedTime).format(dateFormat);
	}
}
