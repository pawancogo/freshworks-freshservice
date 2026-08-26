import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({

	id(i) {
		return ++i;
	},
	alert_id() {
		return faker.random.number({ min: 1, max: 1000 });
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	description() {
		return faker.lorem.sentence();
	},
	message() {
		return faker.lorem.sentence();
	},
	metric_name() {
		return faker.random.word();
	},
	metric_value() {
		return faker.random.number({ min: 1, max: 100 });
	},
	node() {
		return faker.internet.domainName();
	},
	occurrence_time() {
		return faker.date.past().toISOString();
	},
	resource() {
		return faker.random.word();
	},
	severity() {
		return faker.random.arrayElement(['ok', 'warning', 'error', 'critical']);
	},
	workspace_id() {
		return 1;
	},
	custom_fields() {
		return {
			threshold: faker.random.number({ min: 1, max: 100 }),
			business_impact: faker.lorem.sentence(),
			cpu_percentage: faker.random.number({ min: 1, max: 100 }),
		};
	},
	uuid() {
		return faker.random.uuid();
	}
})
