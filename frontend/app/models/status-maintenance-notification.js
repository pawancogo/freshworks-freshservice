import Model, { attr } from '@ember-data/model';

export default class StatusMaintenanceNotificationModel extends Model {

	@attr('number') trigger;

	@attr('raw') options;
}
