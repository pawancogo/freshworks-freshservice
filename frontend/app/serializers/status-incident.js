import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
export default class StatusIncidentSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	
	/*
	* Override ID extraction to avoid Incident ID conflicts in Ember Data.
	*
	* Each Status Page has its own set of Incidents, where IDs restart
	* from 1, 2, 3… per status page (not globally).
	*
	* Example:
	*   Status Page A → Incident 1
	*   Status Page B → Incident 1
	*
	* Since Ember Data identifies records only by `id`,
	* incidents from different status pages can conflict.
	*
	* To ensure uniqueness, we use a composite key:
	*   <status_page_id>:<incident_id>
	*
	* This prevents conflicts during incident-specific operations
	* across multiple status pages.
	*/
	extractId(modelClass, resourceHash) {
		if (resourceHash.status_page_id && resourceHash.id) {
			// For composite key, construct from both fields
			const statusPageId = resourceHash.status_page_id;
			const incidentId = resourceHash.id;
			return `${statusPageId}:${incidentId}`;
		}
		return super.extractId(modelClass, resourceHash);
	}

	attrs = {
		impactedServices: {
			deserialize: 'records'
		},
		// Don't serialize statusPage relationship
		statusPage: {
			serialize: false
		}
	}

	modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'incident' || payloadKey === 'incidents') {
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
		return super.normalize(modelClass, resourceHash, prop);
	}

	serialize(snapshot, options) {
		const record = snapshot.record;
		const json = super.serialize(snapshot, options);
		
		// Serialize impacted services with correct ID field
		// NOTE: In ITAM mode, status-service records are created client-side with temporary IDs.
		// The actual ITAM service ID is stored in settings.external_entity_id, which is what
		// the backend expects. We cannot use service.id directly as it's the Ember Data record ID,
		// not the ITAM/ITIL service ID.
		json.impacted_services = record.impactedServices?.map((service) => {
			// External entities (ITAM services) have external_entity_id in settings
			// Legacy services use the model's id directly
			const serviceId = service.settings?.external_entity_id || service.id;
			
			return { 
				id: +serviceId, 
				status: service.status 
			};
		});
		
		return json
	}

}
