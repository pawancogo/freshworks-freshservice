import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
const CHANNEL_TYPES = ['Public', 'Private'];

// (model's actual attrs are underscore-cased and simple getters & traits are camel-cased)
export default Factory.extend({
	id(i) {
		return ++i;
	},
	channel_name() {
		return faker.name.firstName();
	},
	channel_id(i) {
		return ++i;
	},
	type() {
		return faker.random.arrayElement(CHANNEL_TYPES);
	},
	is_archived() {
			return faker.random.boolean();
	},
	is_whitelisted() {
			return faker.random.boolean();
	},
	workspaceId() {
		return faker.random.uuid();
	},
	// tba other attrs
});
