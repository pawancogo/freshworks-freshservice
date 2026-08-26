import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const WORK_SCHEDULE_NAMES = [
	'Standard Schedule',
	'Flexible Schedule',
	'Night Shift',
	'Weekend Schedule',
	'9-5 Business Hours',
	'24/7 Support Schedule'
];
export default Factory.extend({
	id(i) {
		return ++i;
	},

	name() {
		return faker.random.arrayElement(WORK_SCHEDULE_NAMES);
	}
});
