import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return i;
	},
	downstream_relation() {
		return faker.random.word();
	},
	upstream_relation() {
		return faker.random.word();
	}
});
