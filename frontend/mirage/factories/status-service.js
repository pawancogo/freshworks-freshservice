import {
	COMPONENT_TYPES,
	SERVICE_STATUS_NAMES,
} from 'freshservice/constants/admin/status-page/common';
import ServiceComponent from 'freshservice/mirage/factories/service-component';

import faker from 'faker';

export default ServiceComponent.extend({
	type() {
		return COMPONENT_TYPES.SERVICE;
	},
	settings() {
		return {
			uptime_history: true,
			start_date: faker.date.past().toISOString(),
		};
	},
	status() {
		return SERVICE_STATUS_NAMES.PARTIAL_OUTAGE;
	},
	afterCreate(statusService, server) {
		if (!statusService.service) {
			const service = server.create('service');
			statusService.update({ service });
		}
		statusService.settings.external_display_id =
			statusService.service.display_id;
		statusService.settings.external_id = statusService.service.id;
		if (statusService.service.workspace_id != null) {
			statusService.settings.workspace_id = statusService.service.workspace_id;
		}
	},
});
