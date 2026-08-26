import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class SubscriberGroupSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	attrs = {
		subscribedServices: {
			serialize: 'ids',
			deserialize: 'records'
		},
		subscriberFormRouteType: { serialize: false },
	}

	normalize(modelClass, resourceHash) {
		const subscription = resourceHash.subscription;
		if (subscription) {
			if (subscription.service_ids !== undefined) {
				resourceHash.service_ids = subscription.service_ids;
			}
			if (subscription.subscribe_all_services !== undefined) {
				resourceHash.subscribe_all_services = subscription.subscribe_all_services;
			}
		}
		return super.normalize(modelClass, resourceHash);
	}

	serialize(snapshot) {
		const json = super.serialize(...arguments);
		const record = snapshot.record;
		const extRef = record.externalReference;

		delete json.subscriber_form_route_type;

		// external_reference is only needed on create; skip on edit
		if (record.isNew && extRef?.id != null) {
			json.external_reference = { id: Number(extRef.id) };
		} else {
			delete json.external_reference;
		}
		const subscribedServiceIds = json.subscribed_service_ids;
		// Remove internal/unused fields from payload
		delete json.subscribed_service_ids;
		delete json.is_stakeholder;

		// Move subscription-related fields under subscription object
		delete json.service_ids;
		delete json.subscribe_all_services;

		json.subscription = {
			service_ids: record.subscribeAllServices
				? []
				: (subscribedServiceIds || []).filter(id => String(id) !== '-1'),
			subscribe_all_services: record.subscribeAllServices ?? false,
		};

		return json;
	}

}
