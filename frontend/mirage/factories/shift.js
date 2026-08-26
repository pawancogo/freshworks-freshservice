import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	name() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence();
	},
	timezone() {
		return faker.random.arrayElement(['Chennai', 'London', 'Paris']);
	},
	start_date() {
		let currentDate = new Date();
		return currentDate.toISOString();
	},
	end_date() {
		return null;
	},
	status: 'ACTIVE',
	afterCreate(shift, server) {
		if(!shift.rosters.length) {
			shift.update({ rosters: server.createList('roster', 1) });
		}
	}
});
