import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return ++i;
	},

	name(i) {
		return `scenario ${++i}`;
	},

	description() {
		return faker.lorem.sentence();
	},

	visibility() {
		return faker.random.arrayElement(["shared", "personal"]);
	},

	createdAt() {
		return faker.date.past().toISOString();
	},

	updatedAt() {
		return faker.date.past().toISOString();
	}
});
