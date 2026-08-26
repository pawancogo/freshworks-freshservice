import { inject as service } from '@ember/service';
import ServiceComponentSerializer from './service-component';

export default class StatusServiceSerializer extends ServiceComponentSerializer {

	@service currentAccount;

	attrs = {
		// Don't serialize the service relationship (it's only for frontend reference)
		service: {
			serialize: false
		}
	};

	normalize(typeClass, hash) {
		// Handle service ID and name based on mode
		if (this.currentAccount.hasTempFeature('itam_powered_from_device42')) {
			// ITAM mode: Use external_entity_id for D42 services
			hash.service = hash.settings?.external_entity_id || null;
			// Use external_entity_name from settings; fall back to status service name
			// Use underscore key so ActiveModelSerializer picks it up correctly
			hash.service_name = hash.settings?.external_entity_name || hash.name;
		} else {
			// Legacy mode: Use external_display_id to reference ITIL service
			hash.service = hash.settings?.external_display_id || null;
		}
		return super.normalize(...arguments);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		
		// Remove serviceName from root level - it's frontend-only
		delete json.service_name;
		
		// Filter settings based on ITAM mode to match backend contract
		if (json.settings && this.currentAccount.hasTempFeature('itam_powered_from_device42')) {
			// ITAM mode: Remove legacy fields from settings
			delete json.settings.external_display_id;
			delete json.settings.external_id;
			// Remove external_entity_name - it's frontend-only for displaying D42 service names
			delete json.settings.external_entity_name;
		} else if (json.settings) {
			// Legacy mode: Remove ITAM fields from settings
			delete json.settings.external_entity_id;
			delete json.settings.external_entity_type;
			delete json.settings.external_entity_name;
		}
		
		return json;
	}
}
