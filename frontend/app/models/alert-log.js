import Model, { attr } from '@ember-data/model';

export default class AlertLogModel extends Model {
	@attr('string') metricValue;
	@attr('string') metricName;
	@attr('string') message;
	@attr('string') severity;
	@attr('string') node;
	@attr('string') resource;
	@attr('string') description;
	@attr('string') uuid;
	@attr('date') occurrenceTime;
	@attr('number') alertId;
	@attr({}) additionalInfo;
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) customFields;
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) payload;
}
