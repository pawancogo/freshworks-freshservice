import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const STATES = ['not_initiated', 'completed', 'partially_failed'];

export default Factory.extend({
	id(i) {
		return ++i;
	},

	name(i) {
		return `Config Set ${++i}`;
	},

	updated_at() {
		return faker.date.past().toISOString();
	},

	status(){
		return faker.random.arrayElement(STATES);
	},

	synced_by: 1,

	source_instance_name: 'sandbox account'
});
