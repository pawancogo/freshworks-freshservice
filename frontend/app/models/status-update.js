import Model, { attr, belongsTo } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import moment from 'moment';

/* eslint-disable ember/no-computed-properties-in-native-classes -- ember-cp-validations iso-date options */
const Validations = buildValidations({
	message: [
		validator('presence', {
			presence: true,
			ignoreBlank: true
		}),
		validator('length', {
			min: 1,
			max: 4096
		})
	],
	postedOn: [
		validator('presence', true),
		validator('iso-date', {
			onOrBefore: 'now',
			precision: 'time',
		}),
		validator('iso-date', {
			onOrAfter: computed.reads('model.startedAt'),
			precision: 'time',
		}),
	]
});
/* eslint-enable ember/no-computed-properties-in-native-classes */
export default class StatusUpdateModel extends Model.extend(Validations) {

	@attr('string') message;
	@attr('iso-date') postedOn;
	@attr('iso-date', { readOnly: true }) createdAt;
	@attr('iso-date', { readOnly: true }) updatedAt;
	@attr('number') userId;
	@attr('boolean') resolutionNote;
	@attr('number') visibility;
	@attr('array') notify_channels;

	//Status Page Incident id
	@belongsTo('status-incident', { inverse: 'incidentUpdates' }) incident;
	@belongsTo('status-maintenance', { inverse: 'maintenanceUpdates' }) maintenance;
	@belongsTo('agent', { readOnly: true }) user;
	@belongsTo('status-page/disruption-status') status;

	get startedAt() {
	  let dateTimeField = this.maintenance.get('createdAt') || this.incident.get('startedAt');
		return dateTimeField && moment(dateTimeField);
	}

	get statusId() {
		return this.status?.get('id');
	}

	set statusId(id) {
		this.status = id ? this.store.peekRecord('status-page/disruption-status', id) : null;
	}
}
