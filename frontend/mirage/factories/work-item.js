import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	title() {
		return faker.name.title();
	},
	status() {
		return faker.random.word();
	},
	type() {
		return faker.random.word();
	},
	first_name() {
		return faker.name.firstName();
	},
	last_name() {
		return faker.name.lastName();
	},
	reporter() {
		return `${this.first_name || ''} ${this.last_name || ''}`;
	},
	assignee() {
		return this.reporter;
	},
	entityWebUrl() {
		return faker.internet.url();
	},
	created_at() {
		return faker.date.past().toISOString();
	}
});
