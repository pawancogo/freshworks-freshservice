import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	name() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence();
	},
	status() {
		return 'ACTIVE';
	},
	workspace_id() {
		return  faker.random.number({ min: 8, max: 9 });
	},
});
