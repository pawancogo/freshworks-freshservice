import { attr } from '@ember-data/model';
import Fragment from 'ember-data-model-fragments/fragment';
import moment from 'moment';
/**
 * StatusPage Service settings
 */
export default class StatusServiceSettingsFragment extends Fragment {

	@attr('boolean', {
		defaultValue() {
			return true;
		}
	}) uptime_history;
	@attr('date', {
		defaultValue() {
			return moment().subtract(90, 'days').toDate();
		}
	}) start_date;
	
	// === LEGACY PROPERTIES (will be removed during flag cleanup) ===
	// Display ID of the service in Freshservice (ITIL mode only)
	@attr('number') external_display_id;
	// ID of the service in Freshservice (ITIL mode only)
	@attr('number') external_id;
	
	// === NEW ITAM PROPERTIES (used when itam_powered_from_device42 flag enabled) ===
	// External entity ID (ITAM service ID, e.g., Device42 service ID)
	@attr('number') external_entity_id;
	// External entity type (e.g., "device42_service")
	@attr('string') external_entity_type;
	// External entity name (ITAM service name, e.g., D42 service name)
	@attr('string') external_entity_name;
	
	// Workspace ID of the service (used in multi-workspace mode)
	@attr('number') workspace_id;

}
