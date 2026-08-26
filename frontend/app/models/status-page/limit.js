import Model, { attr } from '@ember-data/model';

export default class StatusPageLimitModel extends Model {
	@attr('string') type;
	@attr('number') total_quota;
	@attr('number') max_live_statuses;
	@attr('number') used_quota;
	@attr('number') current_live_statuses;
}