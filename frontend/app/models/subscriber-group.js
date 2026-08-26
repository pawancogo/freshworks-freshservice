import { attr, hasMany } from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import TrackRelationshipBase from './base/track-relationship-base';
import { SUBSCRIBER_SERVICE_SELECTION_LIMITS } from 'freshservice/constants/admin/status-page/subscriber';

const Validations = buildValidations({
	externalReference: validator('subscriber-group-external-reference', {
		dependentKeys: ['model.isNew', 'model.externalReference'],
	}),
	subscribedServices: [
		validator('has-many'),
		validator('length', {
			min: SUBSCRIBER_SERVICE_SELECTION_LIMITS.min,
			max: SUBSCRIBER_SERVICE_SELECTION_LIMITS.max,
			messageKey: 'fs.status_page.subscribers.new.validation.no_service'
		})
	]
});

export default class SubscriberGroupModel extends TrackRelationshipBase.extend(Validations) {
	@attr('string') name;
	@attr('boolean') verified;
	@attr('number') type;
	@attr('number') status;
	@attr('string') timezone;
	@attr('date') createdAt;
	@attr('date') updatedAt;
	@attr('boolean', { defaultValue: false }) subscribeAllServices;
	@attr('raw', { defaultValue: () => [] }) serviceIds;
	@attr('boolean', { defaultValue: true }) verificationRequired;
	@attr('boolean') isStakeholder;
	@attr('raw') externalReference;
	@attr('string') subscriberFormRouteType;
	@hasMany('status-service') subscribedServices;
}
