import Model, { attr } from '@ember-data/model';
import {inject as service} from '@ember/service';

export default class StatusPageEmbedModel extends Model {
	@service moment;
	@service dateTimeFormats;

	@attr('string') name;

	@attr('iso-date', { readOnly: true }) createdAt;

	@attr('iso-date', { readOnly: true }) updatedAt;

	@attr('number') updatedBy;

	@attr('number') style;

	get updatedAtDate() {
		const dateFormat = this.dateTimeFormats.getFormat["dateWithoutDayFormatted"];
		return this.moment.moment(this.updatedAt).format(dateFormat);
	}

	get isUpdated() {
		return this.moment.moment(this.updatedAt).isAfter(this.moment.moment(this.createdAt));
	}
}
