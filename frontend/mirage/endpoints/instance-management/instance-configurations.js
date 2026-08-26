import INSTANCE_CONFIGS, { JOURNEY_INSTANCE_CONFIGS } from "freshservice/mirage/fixtures/instance-management/instance-configurations";
import CONFIG_TYPES from "freshservice/mirage/fixtures/instance-management/configuration-types";

export default function instanceConfigurationsRoutes(server) {

	server.get('/api/_/ws/:id/instance-management/instance-configurations', (schema, request) => {
		const moduleType = request.queryParams['module_type'];
		if (moduleType === 'JourneyConfiguration') {
			return JOURNEY_INSTANCE_CONFIGS;
		}
		return INSTANCE_CONFIGS;
	});

	server.get('/api/_/ws/:id/instance-management/instance-configurations/configuration-types', () => (CONFIG_TYPES));
}
