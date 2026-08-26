import { Factory } from 'ember-cli-mirage';
import faker from "faker";

export default Factory.extend({
	id(i) {
		return `${i}`;
	},

	name() {
		return faker.random.word();
	},

	description() {
		return faker.lorem.sentence();
	},

	active() {
		return faker.random.boolean();
	},
});
