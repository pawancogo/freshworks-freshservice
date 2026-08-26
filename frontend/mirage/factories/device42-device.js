import { Factory } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	device_id(i) {
		return i + 100; // Start from 101 to match existing test data
	},
	name() {
		return `Device42 ${faker.commerce.productName()}`;
	},
	asset_no(i) {
		return `D42-${String(i + 1).padStart(3, '0')}`;
	},
	department_id() {
		return faker.random.number({ min: 1, max: 10 });
	},
	location_id() {
		return faker.random.number({ min: 1, max: 10 });
	}
});
