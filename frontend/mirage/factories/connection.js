import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({

	id(i) {
		return ++i;
	},

	credentials_store_id() {
		return faker.random.arrayElement([1]);
	},

	installed_application_id() {
		return faker.random.number({ min: 0, max: 999 });
	},

	connection_name() {
		return faker.random.word();
	},

	app_meta() {
		return {
            org_name: faker.random.word(),
            host_name: faker.random.word()
        };
	},
	connection_status() {
		return faker.random.arrayElement(['success', 'exception']);
	}
})
