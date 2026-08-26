import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return i + 101;
	},
	title() {
		return faker.random.word();
	},
	description() {
		return faker.random.word();
	}
});
