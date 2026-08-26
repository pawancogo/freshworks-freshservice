import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
export default class StatusMaintenanceSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	primaryKey = 'id';

	// Override the key construction
	extractId(modelClass, resourceHash) {
		if (resourceHash.status_page_id && resourceHash.id) {
			// For composite key, construct from both fields
			const statusPageId = resourceHash.status_page_id;
			const maintenanceId = resourceHash.id;
			return `${statusPageId}:${maintenanceId}`;
		}
		return super.extractId(modelClass, resourceHash);
	}

	attrs = {
		impactedServices: {
			deserialize: 'records'
		},
		notifications: {
			serialize: 'records',
			deserialize: 'records'
		},
		statusPage: {
			serialize: false
		}
	}

	modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'maintenance' || payloadKey === 'maintenances') {
			return super.modelNameFromPayloadKey(`status_${payloadKey}`);
		} else {
			return super.modelNameFromPayloadKey(...arguments);
		}
	}

	// Overriding normalize method
	normalize(modelClass, resourceHash, prop) {
		// Normalize title and description using unEscapeSpecialChars
		['title', 'description'].forEach((keyValue) => {
			const fieldValue = resourceHash[keyValue];
			if (fieldValue) {
				resourceHash[keyValue] = unEscapeSpecialChars(fieldValue);
			}
		});
		
		// Handle impacted_services with composite keys
		if (resourceHash.impacted_services) {
			resourceHash.impacted_services = resourceHash.impacted_services.map(service => {
				return { id: service.id, type: 'status-service' };
			});
		}
		return super.normalize(modelClass, resourceHash, prop);
	}

	serialize(snapshot, options) {
		const record = snapshot.record;
		const json = super.serialize(snapshot, options);
		//TODO:ITOM:SM: Revisit serializing notifications
		//Notifications are becoming dirty though there is no change in values when status maintenance is made dirty
		if(snapshot.adapterOptions?.ignoreNotifications && json.notifications) {
			delete json.notifications;
		}
		
		// Serialize impacted services with correct ID field
		// NOTE: In ITAM mode, status-service records are created client-side with temporary IDs.
		// The actual ITAM service ID is stored in settings.external_entity_id, which is what
		// the backend expects. We cannot use service.id directly as it's the Ember Data record ID,
		// not the ITAM/ITIL service ID.
		json.impacted_services = record.impactedServices?.map((service) => {
			// External entities (ITAM services) have external_entity_id in settings
			// Legacy services use the model's id directly
			const serviceId = service.settings?.external_entity_id || service.id;
			return +serviceId;
		});
		
		return json;
	}

}
