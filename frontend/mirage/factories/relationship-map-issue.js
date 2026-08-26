import { Factory } from "ember-cli-mirage";
import faker from "faker";

const CHANGE_TYPES = [
	'Minor',
	'Standard',
	'Major',
	'Emergency'
];

export default Factory.extend({
	id(i) {
		return i;
	},
    requester_id(i) {
		return i;
	},
    human_display_id() {
		return faker.random.word();
	},
	requester_name() {
		return faker.random.word();
	},
	change_type() {
		return faker.random.arrayElement(CHANGE_TYPES);
	},
	subject() {
		return faker.lorem.sentence();
	},
    created_at() {
		return faker.date.past().toISOString();
	},
	due_by() {
		return faker.date.past().toISOString();
	},
    planned_start_date() {
		return faker.date.past().toISOString();
	},
	planned_end_date() {
		return faker.date.past().toISOString();
	},
    work_start_date() {
		return faker.date.past().toISOString();
	},
	work_end_date() {
		return faker.date.past().toISOString();
	}
});
