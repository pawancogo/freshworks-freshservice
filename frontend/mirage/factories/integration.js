import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';
import { HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES } from 'freshservice/constants/ams/integration';

const AUTH_TYPES = ['header', 'params'];

const getPayload = (type) => type === 'email' ? ({
		from: faker.internet.email(),
		subject: faker.lorem.sentence(10),
		body_html: faker.lorem.sentence(200),
		body_text: faker.lorem.sentence(200),
	}) : ({
		key: faker.random.word(),
		value: faker.random.word(),
	});

export default Factory.extend({

	alert_aggregation_fields() {
		return Array.from({ length: 2 }, () => faker.random.word());
	},
	alerts() {
		return false;
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	description() {
		return faker.lorem.sentence(50);
	},
	email() {
		return null;
	},
	name() {
		return faker.random.word();
	},
	state() {
		return 2; // Integration is in enabled state
	},

	workspace_id() {
		return faker.random.number({ min: 7, max: 9 });
	},
	verified() {
		return faker.random.boolean();
	},
	asset_mapping_settings() {
		return {};
	},
	pending_payload() {
		return {};
	},
	payload() {
		return {
			entity: faker.lorem.sentence(),
			host_ip: faker.internet.ip(),
			message: faker.lorem.sentence(),
			resource: faker.lorem.sentence(),
			severity: faker.lorem.sentence(),
			host_name: faker.lorem.sentence(),
			technician: faker.lorem.sentence(),
			description: faker.lorem.sentence(),
			metric_name: faker.lorem.sentence(),
			monitor_type: faker.lorem.sentence(),
			monitor_group: faker.lorem.sentence(),
			attribute_value: faker.lorem.sentence(),
			occurrence_time: faker.date.past().toISOString(),
		};
	},
	advanced_settings() {
		return {
			reopen_interval: faker.random.boolean() ? 30 : 60,
			// reopen_interval: faker.random.number({ min: 0, max: 60 }),
			reset_acknowledge_by: false,
			aggregation_interval: faker.random.number({ min: 2, max: 15 }),
			store_raw_payload: false
		};
	},
	payload_labels() {
		return {};
	},
	payload_mappings() {
		return {};
	},
	severity_mappings() {
		return {};
	},
	payload_configuration_state() {
			return 3;
	},
	settings() {
		return {
			auth_key: faker.random.alphaNumeric(45),
			auth_type: faker.random.arrayElement(AUTH_TYPES),
			channel: null,
			url: faker.internet.url(),
		};
	},

	withEmail: trait({
		sourceName: 'Email',
		source_id: 20,
		email() {
			return faker.internet.email();
		},
		settings() {
			return {
				auth_key: null,
				auth_type: 'email',
				channel: 'email',
				url: faker.internet.url(),
			};
		}
	}),

	withErrorRunningState: trait({
		running_state() {
			return faker.random.arrayElement(HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES); // Integration is in error state
		}
	}),

	withAuthHeader: trait({
		settings() {
			return {
				auth_key: faker.random.alphaNumeric(45),
				auth_type: 'header',
				channel: null,
				url: faker.internet.url(),
			};
		},
	}),

	withEmailPayload: trait({
		payload() {
			return getPayload('email');
		},
		pending_payload() {
			return getPayload('email');
		}
	}),

	withWebhook: trait({
		payload() {
			return getPayload('webhook');
		},
		pending_payload() {
			return getPayload('webhook');
		},
		sourceName: 'Webhook',
		source_id: 5,
		payload_configuration_state: 1, // { waiting: 1, received: 2, saved: 3, bad_request: 4, unauthorised: 5 }
	}),

	withHourlyReopenInterval: trait({
		afterCreate(integration) {
			integration.advanced_settings.reopen_interval = faker.random.number({ min: 60, max: 1440 });
		},
	}),

	withAlerts: trait({
		alerts() {
			return true;
		}
	}),

	withDisabledState: trait({
		state() {
			return 3; // Integration is in disabled state
		},
	}),

	withVersion2: trait({
		settings() {
			return {
				auth_key: faker.random.alphaNumeric(45),
				auth_type: faker.random.arrayElement(AUTH_TYPES),
				channel: null,
				url: faker.internet.url(),
				payload_mappings_version: 2
			}
		}
	}),

/**
 * After creating an integration, this function associates it with an source from fixtures.
 * If the integration has a `sourceName`, it will find the source with that name.
 * Otherwise, it will associate the integration with a random source.
 *
 * @param {Object} integration - The integration that was just created.
 * @param {Object} server - The server where the sources are stored.
 */
	afterCreate(integration, server) {
		if (!integration.source) {
			const sources = server.schema.sources;
			const sourcesListSize = sources.all().models.length;
			if (sourcesListSize) {
				let source = sources.findBy({ id: Math.floor(Math.random() * sourcesListSize) });
				if (integration.sourceName) {
					source = sources.findBy({ name: integration.sourceName });
				}
				if(integration.sourceName === "Email"){
					integration["settings"]= source.settings;
					if (server.emptyPayload) {
						integration["payload"]={};
					}
				}
				// Update the integration to associate it with the existing source
				integration.update({ source });
			}
		}
	},
});
