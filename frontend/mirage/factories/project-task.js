import { Factory } from "ember-cli-mirage";
import faker from "faker";
const priority = ['Low', 'Medium', 'High'];
const status = ['Open', 'In Progress', 'In Review'];
const EFFORT = [
	'1h',
	'2h 30m',
	'0h 30m',
	'2h 20m',
	'2h'
];
export default Factory.extend({
	id(i) {
		return i;
	},

	key(i) {
		return `TEST-${i}`;
	},

	title() {
		return faker.lorem.sentence(10);
	},

	start_date() {
		return faker.date.past().toISOString();
	},

	due_by() {
		return faker.random.boolean() ? faker.date.past().toISOString() : null;
	},

	effort() {
		return faker.random.boolean() ? faker.random.arrayElement(EFFORT) : null;
	},

	status(){
		return faker.random.arrayElement(status);
	},

	priority(){
		return faker.random.arrayElement(priority);
	}

})
