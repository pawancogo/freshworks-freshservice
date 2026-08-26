import ApplicationSerializer from './application';
import { MAINTENANCE_REMINDERS_ENUMS } from 'freshservice/constants/admin/status-page/maintenance';

export default class StatusMaintenanceNotificationSerializer extends ApplicationSerializer {
	// Overriding normalize method
	normalize(modelClass, resourceHash, prop) {
		const { trigger } = resourceHash || {};
		if (trigger) {
			resourceHash.trigger =
				MAINTENANCE_REMINDERS_ENUMS[trigger.toUpperCase()] || trigger;
		}
		return super.normalize(modelClass, resourceHash, prop);
	}
}
