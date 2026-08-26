import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const EVENT_TYPES = ['integration_created', 'integration_deleted', 'integration_disabled', 'integration_enabled', 'alert_created', 'unauthorised', 'bad_request'];
export default Factory.extend({
	payload() {
		const eventType = faker.random.arrayElement(EVENT_TYPES);
		return {
			model_properties: {
				event: eventType,
				model: 'AmsIntegration',
				code: eventType,
			},
			event_info: { 'ip_address': null },
			actor: {
				'name': 'System',
				'type': 0,
				'id': 0
			},
			action_epoch: faker.date.past().getTime()
		}
	},

	afterCreate(debugLog, server) {
		const integration = server.create('integration');
		const debugLogModelProps = debugLog.payload.model_properties;
		debugLogModelProps.name = integration.name;
		debugLogModelProps.id = integration.id;
		debugLogModelProps.meta = { source_id: integration.sourceId };
	}
})
